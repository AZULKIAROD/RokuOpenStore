#!/usr/bin/env python3
"""Converte um zip de canal Roku para o formato .rokuapp.json da RokuOpenStore.

O arquivo gerado contem TUDO do app original como texto:
- metadados (nome, desenvolvedor, creditos, licenca, versao)
- telas/elementos/acoes declarativas (definidas na receita de conversao)
- assets binarios (imagens, audios, fontes) embutidos em base64
  (a loja decodifica para tmp:/ na TV e usa nos nos SceneGraph)
- inventario dos arquivos originais (nome + tamanho), para auditoria

Uso: converter.py <app.zip> <receita.json> <saida.rokuapp.json>
A receita traz telas/acoes e a lista de assets a embutir (ou "todos").
"""
import base64, json, mimetypes, os, sys, zipfile

def main():
    zip_path, receita_path, saida = sys.argv[1], sys.argv[2], sys.argv[3]
    receita = json.load(open(receita_path, encoding="utf-8"))
    z = zipfile.ZipFile(zip_path)
    nomes = [n for n in z.namelist() if not n.endswith("/")]
    pedidos = receita.get("assets", [])
    if pedidos == "todos":
        pedidos = [n for n in nomes if os.path.splitext(n)[1].lower() in
                   (".png", ".jpg", ".jpeg", ".gif", ".mp3", ".wav", ".ogg", ".ttf", ".otf")]
    assets = {}
    for caminho in pedidos:
        if caminho not in nomes:
            print(f"  aviso: asset nao encontrado no zip: {caminho}")
            continue
        dados = z.read(caminho)
        assets[caminho] = {
            "mime": mimetypes.guess_type(caminho)[0] or "application/octet-stream",
            "bytes": len(dados),
            "base64": base64.b64encode(dados).decode(),
        }
    app = dict(receita)
    app["formato"] = "rokuapp/1"
    app["assets"] = assets
    app["arquivosOriginais"] = [
        {"caminho": n, "bytes": z.getinfo(n).file_size} for n in nomes
    ]
    with open(saida, "w", encoding="utf-8") as f:
        json.dump(app, f, ensure_ascii=False)
    print(f"{saida}: {os.path.getsize(saida)/1024:.0f} KB, {len(assets)} assets em base64")

if __name__ == "__main__":
    main()
