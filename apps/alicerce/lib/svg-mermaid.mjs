// O nome acessível do diagrama fica no contêiner (role="img" + aria-label). O <svg> do Mermaid traz
// role="graphics-document" sem nome, o que o axe aponta (svg-img-alt). Aqui o svg vira decorativo.
export function svgDecorativo(svg) {
  return svg.replace(/<svg\b[^>]*>/, (tag) =>
    tag
      .replace(/\s(?:role|aria-roledescription|aria-labelledby|aria-describedby)="[^"]*"/g, '')
      .replace(/<svg\b/, '<svg aria-hidden="true" focusable="false"')
  );
}
