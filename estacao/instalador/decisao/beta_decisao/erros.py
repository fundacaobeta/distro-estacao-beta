"""Erros da decisao. Cada um leva um codigo curto, estavel, usado pelo CLI e pelos testes."""


class ErroDecisao(Exception):
    codigo = "decisao"

    def __init__(self, mensagem, codigo=None):
        super().__init__(mensagem)
        if codigo:
            self.codigo = codigo


class ErroAutenticacao(ErroDecisao):
    codigo = "autenticacao"


class ErroPrecadastro(ErroDecisao):
    codigo = "precadastro"


class ErroCancelado(ErroDecisao):
    codigo = "cancelado"
