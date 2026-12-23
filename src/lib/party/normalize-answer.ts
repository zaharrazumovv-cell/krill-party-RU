/** Deterministic normalization for Russian answer uniqueness. */
export function normalizeAnswer(input:string):string{return input.normalize("NFKC").toLocaleLowerCase("ru-RU").replace(/ё/g,"е").replace(/[«»„“”"'\x60]/g,"").replace(/[^\p{L}\p{N}\s-]/gu," ").replace(/[-\s]+/g," ").trim()}
