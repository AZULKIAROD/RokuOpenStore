# Contribuindo com a RokuOpenStore

Qualquer pessoa pode enviar o seu app/jogo Roku para a loja, corrigir o catálogo ou melhorar o código da loja. Tem dois caminhos: **Issue** (mais fácil, sem mexer em código) e **Pull Request** (você mesmo adiciona).

## Caminho 1 — Enviar seu app por Issue (recomendado)

1. Abra uma issue usando o template **"Enviar meu app para a loja"**:
   https://github.com/AZULKIAROD/RokuOpenStore/issues/new/choose
2. Preencha: **nome do app, desenvolvedor, link do projeto, licença, descrição, categoria, versão e prints** (arraste as imagens na issue).
3. A gente confere a licença, converte o app para ComponentLibrary, gera o `.pkg` assinado com a chave da loja, adiciona ao `catalogo.json` e ao `CREDITOS.md` — com o crédito para você, e o seu app mantendo a licença original dele.

Não precisa saber BrightScript nem gerar pacote nenhum: mandou o link do projeto e os prints, o resto é com a gente. Se preferir, envie o app já convertido em `.rokuapp.json` (especificação no README) por Issue ou PR em `apps-codigo/`.

## Caminho 2 — Pull Request

Para quem quer adicionar direto:

1. Faça fork do repositório e crie uma branch.
2. Adicione a entrada do app em `catalogo.json` (formato no README, seção "Como adicionar um app").
3. Adicione a linha do app em `CREDITOS.md` (nome, desenvolvedor, repositório original, licença, nota de IP se houver).
4. Pôster em `images/apps/<slug>.jpg`, capturas em `images/shots/<slug>-0.jpg`, `-1.jpg`... e o pacote em `pkgs/<slug>.pkg` — binários vão via Release, combine na issue/PR antes de commitar arquivo grande.
5. Abra o PR explicando o app e a licença dele.

Melhorias no código da loja (`loja/`) também são bem-vindas por PR: BrightScript/SceneGraph, textos em PT-BR, sem quebrar o fallback offline do catálogo embutido.

## Regras simples

- **Só envie app seu ou com licença que permita distribuir.** Se usar marca/IP de terceiros, declare na issue/PR — o app entra marcado `status: terceiros`, sem esconder.
- **Crédito sempre:** todo app entra no `CREDITOS.md` com autor e repositório original. Cada app mantém a licença dele; a MIT do repo cobre só a loja.
- **Nunca commite chave de desenvolvedor Roku** (`.key`, senha, etc.) — o `.gitignore` já bloqueia, mas confira antes do push.
- Autor querendo correção de crédito ou remoção do seu app: abra issue com o template **"Bug, correção ou remoção"** que a gente resolve.


- **Idiomas:** a loja é EN/PT/ES (inglês por padrão). Se puder, envie os textos do app nos 3 idiomas no formato `{"en": "...", "pt": "...", "es": "..."}` ou via `idiomas.textos` + `"@chave"` (especificação no README). Só um idioma também serve — declare em `idiomas.suportados` e o resto usa fallback.

## Issues

Bugs da loja, app que não abre, crédito errado, pedido de remoção: abra uma issue.
Responder e organizar as issues faz parte da rotina do projeto — se demorar um pouco, é fila, não esquecimento. 🙂
