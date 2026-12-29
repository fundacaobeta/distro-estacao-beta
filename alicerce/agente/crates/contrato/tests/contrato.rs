use contrato::{nativo::Mensagem, Evento, Origem};
use jsonschema::Validator;
use serde_json::{json, Value};

const SCHEMA: &str = include_str!("../../../contrato/beta.telemetria.v1.schema.json");
const ID: &str = "0190a1b2-c3d4-7e5f-8a6b-1c2d3e4f5a6b";

fn schema_raiz() -> Validator {
    jsonschema::validator_for(&serde_json::from_str::<Value>(SCHEMA).unwrap()).unwrap()
}

/// Validador de uma definicao de `$defs`.
fn schema_def(nome: &str) -> Validator {
    let mut s: Value = serde_json::from_str(SCHEMA).unwrap();
    let defs = s["$defs"].clone();
    s = json!({"$ref": format!("#/$defs/{nome}"), "$defs": defs});
    jsonschema::validator_for(&s).unwrap()
}

fn envelope(tipo: &str, dados: Value) -> Value {
    let origem = if tipo.starts_with("saas.") { "extensao" } else { "agente" };
    json!({"schema":"beta.telemetria/v1","id":ID,"ts":"2026-12-15T10:00:00Z","tenant":"betim",
           "dispositivo":"d-0001","origem":origem,"tipo":tipo,"dados":dados})
}

fn exemplos() -> Vec<Value> {
    let j = json!({"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"});
    let mut uso = json!({"dominio":"exemplo.com.br","contagem":12,"aprovado":true});
    uso.as_object_mut().unwrap().extend(j.as_object().unwrap().clone());
    let mut login = json!({"dominio":"exemplo.com.br","contagem":2,"metodo":"sso","aprovado":false});
    login.as_object_mut().unwrap().extend(j.as_object().unwrap().clone());
    vec![
        envelope("inventario.hardware", json!({
            "cpu":{"modelo":"Intel Core i5","nucleos_fisicos":4,"nucleos_logicos":8,"arquitetura":"x86_64","nivel_x86_64":3},
            "ram_total_mb":8000,"discos":[{"tipo":"ssd","total_mb":256000}],
            "so":{"familia":"linux","nome":"Debian GNU/Linux","versao":"13","kernel":"6.12.0"}})),
        envelope("inventario.software", json!({"itens":[
            {"nome":"chromium","versao":"130.0","origem":"dpkg"},{"nome":"artcraft","versao":null,"origem":"rpm"}]})),
        envelope("saude.recursos", json!({"janela_inicio":"2026-12-15T09:55:00Z","janela_fim":"2026-12-15T10:00:00Z",
            "amostras":5,"cpu_pct_media":12.5,"cpu_pct_max":40.0,"ram_pct_media":50.0,"ram_pct_max":55.0,"disco_pct_max":61.0})),
        envelope("conformidade.politica", json!({"politica":"chromium-gerenciado","estado":"divergente","codigo":"ext-extra"})),
        envelope("saas.uso", uso),
        envelope("saas.login", login),
        envelope("agente.estado", json!({"versao":"0.1.0","fila_eventos":3,"fila_bytes":900,"erros_envio":0,"descartados":0,"uptime_s":60})),
        envelope("evento_trava", json!({"trava":"fapolicyd","fonte":"audit_log","codigo":"deny_audit","ocorrencias":3})),
    ]
}

#[test]
// CA1 gestao/agente-beta
fn exemplos_validos_passam_no_schema_e_nos_tipos() {
    let raiz = schema_raiz();
    for e in exemplos() {
        assert!(raiz.is_valid(&e), "schema recusou {e}");
        let ev: Evento = serde_json::from_value(e.clone()).unwrap();
        ev.validar().unwrap_or_else(|x| panic!("tipos recusaram {e}: {x}"));
        assert_eq!(serde_json::to_value(&ev).unwrap(), e, "ida e volta difere");
    }
}

#[test]
// CA1 gestao/agente-beta
fn campos_proibidos_sao_rejeitados_em_qualquer_nivel() {
    let raiz = schema_raiz();
    for proibido in ["url", "titulo", "email", "usuario"] {
        for base in exemplos() {
            // no topo de dados
            let mut e = base.clone();
            e["dados"][proibido] = json!("x");
            assert!(!raiz.is_valid(&e), "schema aceitou {proibido} em {}", base["tipo"]);
            let ev: Evento = serde_json::from_value(e).unwrap();
            assert!(ev.validar().is_err(), "tipos aceitaram {proibido} em {}", base["tipo"]);
        }
        // aninhado (hardware.cpu e item de software)
        let mut hw = exemplos().remove(0);
        hw["dados"]["cpu"][proibido] = json!("x");
        assert!(!raiz.is_valid(&hw));
        assert!(serde_json::from_value::<Evento>(hw).unwrap().validar().is_err());
        let mut sw = exemplos().remove(1);
        sw["dados"]["itens"][0][proibido] = json!("x");
        assert!(!raiz.is_valid(&sw));
        assert!(serde_json::from_value::<Evento>(sw).unwrap().validar().is_err());
    }
}

#[test]
fn url_no_lugar_de_dominio_e_rejeitada() {
    let raiz = schema_raiz();
    for d in ["https://exemplo.com.br/rota?q=1", "exemplo.com.br/rota", "Exemplo.com", "semponto", "a.com:8080"] {
        let e = envelope("saas.uso", json!({"dominio":d,"contagem":1,
            "janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"}));
        assert!(!raiz.is_valid(&e), "schema aceitou dominio {d}");
        assert!(serde_json::from_value::<Evento>(e).unwrap().validar().is_err(), "tipos aceitaram {d}");
    }
}

#[test]
// CA1 gestao/agente-beta (campo extra)
fn envelope_invalido_e_rejeitado() {
    let raiz = schema_raiz();
    let base = exemplos().remove(6);
    let mutacoes: Vec<Box<dyn Fn(&mut Value)>> = vec![
        Box::new(|e| e["schema"] = json!("beta.telemetria/v2")),
        Box::new(|e| e["id"] = json!("123")),
        Box::new(|e| e["id"] = json!("0190a1b2-c3d4-4e5f-8a6b-1c2d3e4f5a6b")), // v4
        Box::new(|e| e["origem"] = json!("extensao")),
        Box::new(|e| e["tipo"] = json!("outro.tipo")),
        Box::new(|e| e["extra"] = json!(1)),
        Box::new(|e| { e.as_object_mut().unwrap().remove("tenant"); }),
    ];
    for m in mutacoes {
        let mut e = base.clone();
        m(&mut e);
        assert!(!raiz.is_valid(&e), "schema aceitou {e}");
        let ok = serde_json::from_value::<Evento>(e.clone()).map(|ev| ev.validar().is_ok()).unwrap_or(false);
        assert!(!ok, "tipos aceitaram {e}");
    }
}

#[test]
fn evento_novo_e_valido_e_usa_uuid_v7() {
    let ev = Evento::novo("betim", "d-1", Origem::Agente, "agente.estado",
        json!({"versao":"0.1.0","fila_eventos":0,"fila_bytes":0,"erros_envio":0,"descartados":0,"uptime_s":1}));
    ev.validar().unwrap();
    assert!(schema_raiz().is_valid(&serde_json::from_str::<Value>(&ev.para_linha()).unwrap()));
    assert!(Evento::de_linha(&ev.para_linha()).is_ok());
}

#[test]
fn mensagens_nativas() {
    let req = schema_def("mensagem_nativa");
    let saas = json!({"dominio":"exemplo.com.br","contagem":1,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"});
    let boas = [
        json!({"v":1,"op":"eventos","eventos":[{"tipo":"saas.uso","dados":saas}]}),
        json!({"v":1,"op":"config"}),
    ];
    for m in boas {
        assert!(req.is_valid(&m), "schema recusou {m}");
        serde_json::from_value::<Mensagem>(m).unwrap().validar().unwrap();
    }
    let muitos: Vec<Value> = (0..257).map(|_| json!({"tipo":"saas.uso","dados":{}})).collect();
    let ruins = [
        json!({"v":2,"op":"config"}),
        json!({"v":1,"op":"eventos"}),
        json!({"v":1,"op":"config","eventos":[]}),
        json!({"v":1,"op":"eventos","eventos":muitos}),
        json!({"v":1,"op":"eventos","eventos":[{"tipo":"inventario.hardware","dados":{}}]}),
        json!({"v":1,"op":"config","url":"https://x"}),
    ];
    for (i, m) in ruins.into_iter().enumerate() {
        assert!(!req.is_valid(&m), "schema aceitou a mensagem ruim {i}");
        let ok = serde_json::from_value::<Mensagem>(m).map(|x| x.validar().is_ok()).unwrap_or(false);
        // a mensagem 4 (tipo inventario.*) e barrada ao virar Evento, nao na estrutura da mensagem
        assert_eq!(ok, i == 4, "tipos erraram na mensagem ruim {i}");
    }
    // respostas
    assert!(schema_def("resposta_config").is_valid(&json!({"v":1,"catalogo_aprovado":["exemplo.com.br"],"coleta":{"saas":true}})));
    assert!(!schema_def("resposta_config").is_valid(&json!({"v":1,"catalogo_aprovado":["https://x.com/a"],"coleta":{"saas":true}})));
    assert!(!schema_def("resposta_eventos").is_valid(&json!({"v":1,"ok":false})));
    assert!(schema_def("resposta_eventos").is_valid(&json!({"v":1,"ok":true})));
}

#[test]
// R12/CA8 estacao/travas-shadow-ti: acrescimo aditivo `evento_trava`
fn evento_trava_aceita_o_minimo_e_recusa_conteudo_e_usuario() {
    let raiz = schema_raiz();
    let ok = envelope("evento_trava", json!({"trava":"usbguard","fonte":"journal"}));
    assert!(raiz.is_valid(&ok));
    assert!(serde_json::from_value::<Evento>(ok).unwrap().validar().is_ok());
    let ruins = [
        json!({"trava":"outra","fonte":"journal"}),
        json!({"trava":"sudo","fonte":"arquivo"}),
        json!({"trava":"sudo"}),
        json!({"trava":"sudo","fonte":"journal","caminho":"/home/x/doc.odt"}),
        json!({"trava":"sudo","fonte":"journal","usuario":"maria"}),
        json!({"trava":"sudo","fonte":"journal","codigo":"com espaco"}),
        json!({"trava":"sudo","fonte":"journal","ocorrencias":0}),
    ];
    for d in ruins {
        let e = envelope("evento_trava", d);
        assert!(!raiz.is_valid(&e), "schema aceitou {e}");
        assert!(serde_json::from_value::<Evento>(e).unwrap().validar().is_err());
    }
}

#[test]
fn tipos_anteriores_seguem_validos_sem_evento_trava() {
    // compatibilidade: so o enum foi ampliado; os sete tipos de antes continuam presentes
    for t in ["inventario.hardware","inventario.software","saude.recursos","conformidade.politica","saas.uso","saas.login","agente.estado"] {
        assert!(contrato::TIPOS.contains(&t));
    }
}
