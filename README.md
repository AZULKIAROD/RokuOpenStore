# RokuOpenStore 🏪📺

Loja open-source de apps e jogos para **Roku TV**, feita em **BrightScript/SceneGraph** por **AZULKIAROD**.

Um único `.zip` sideloaded vira uma loja inteira: tela inicial com destaques, categorias (Streaming, Jogos, IPTV, TV, Utilidades, Fotos, Música, Podcast, Notícias...), buscador, página de cada app com capturas de tela, descrição, desenvolvedor e créditos — e o botão **Abrir**, que busca o app no servidor (este repositório no GitHub) e roda dentro da loja.

Catálogo atual: **95 apps**.

## Como funciona

A Roku só permite **1 app sideloaded por vez** no Developer Mode: instalar um segundo substitui o primeiro. Não existe jailbreak público para mudar isso — é limite do firmware.

A RokuOpenStore contorna sem quebrar nada:

1. Você faz sideload de **1 zip só: a loja**.
2. Ao abrir, a loja baixa o **catálogo** deste repositório (`catalogo.json` via `raw.githubusercontent.com`). Se o servidor falhar, ela usa o catálogo embutido no zip.
3. Cada app do catálogo é carregado como **ComponentLibrary** SceneGraph a partir de uma URL (`pkgs/<slug>.pkg` neste repositório).
4. Apertou **Abrir** → a loja baixa a biblioteca, instancia a cena principal do app e mostra na tela. **Voltar** fecha o app e retorna para a loja.

Assim dá para ter 10, 50, 95 apps usando um único slot de sideload.

```
TV (Developer Mode)
└── RokuOpenStore.zip        ← o único sideload
    ├── busca catalogo.json ──► github.com/AZULKIAROD/RokuOpenStore
    └── Abrir app ────────────► pkgs/<slug>.pkg (ComponentLibrary)
```

## Por que precisa copiar/espelhar projetos de outros?

Boa pergunta — não é por gosto, é por necessidade técnica e preservação:

1. **O limite de 1 app.** Os apps originais foram feitos para serem canais completos, instalados um por vez via sideload. Para rodarem dentro da loja, eles precisam ser **reempacotados como biblioteca SceneGraph** (ComponentLibrary). Isso exige pegar o código do projeto, adaptar o `manifest` e a cena principal, e gerar um novo pacote. Não dá para só "linkar" o zip original do autor.
2. **Assinatura com a mesma chave.** A Roku só carrega uma ComponentLibrary se ela for um `.pkg` **assinado com a mesma chave de desenvolvedor** do canal que a carrega (a loja). Ou seja: mesmo que o autor publique um `.pkg`, ele foi assinado com a chave dele e **não roda** dentro da loja. Cada app precisa ser reempacotado e assinado com a chave da RokuOpenStore — por isso o espelhamento neste repositório.
3. **Preservação.** Muitos projetos Roku open-source estão abandonados, sem release, ou somem do GitHub. Espelhar mantém os apps disponíveis e funcionando para quem tem Roku, com crédito ao autor original.
4. **Catálogo único.** Para a loja mostrar nome, descrição, capturas, desenvolvedor e créditos de forma consistente, os metadados de todos os apps ficam reunidos no `catalogo.json` daqui.

**Créditos e licenças:** todo o crédito é dos desenvolvedores originais. **Cada app mantém a licença do seu projeto** (MIT, GPL, Apache, não declarada etc.) — veja [CREDITOS.md](CREDITOS.md) com os 95 apps, autor, repositório original, licença e notas de marca/IP de terceiros. A licença MIT deste repositório cobre **só o código da loja**, não os apps de terceiros. Se você é autor de algum app e quer correção de crédito ou remoção, abra uma issue que a gente resolve.

Apps marcados `status: terceiros` no catálogo usam marca/IP de terceiros (ex.: clones e homenagens) e estão identificados como tal, sem esconder. Confira as licenças antes de redistribuir publicamente.

## Instalar (1 zip só)

1. Ative o **Developer Mode** na Roku: no controle, **Home ×3, Cima ×2, Direita, Esquerda, Direita, Esquerda, Direita**. Anote o IP da TV e crie a senha de desenvolvedor.
2. No PC ou celular na **mesma rede**, abra `http://<IP-da-TV>` no navegador e entre com usuário `rokudev` e a senha que você criou.
3. Clique em **Upload**, escolha `RokuOpenStore.zip` e depois **Install**.
4. A loja aparece na tela inicial da TV. Pronto — os apps vêm do servidor.

> O zip da loja já vem configurado para buscar o catálogo em
> `https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/catalogo.json`
> (veja `loja/data/config.json`). Sem internet ou com o servidor fora do ar, ela usa o catálogo embutido.

## Abrir apps — requisito real (importante)

ComponentLibrary **não** roda um `.zip` de canal comum. Cada app precisa virar biblioteca e ser assinado:

1. Transforme o app em component library: `manifest` com `sg_component_libs_provided=<slug>` e a cena principal exportada (ex.: `MainScene`).
2. Faça sideload da biblioteca numa TV em Developer Mode e use **Package** no instalador web, com a **mesma chave de desenvolvedor da loja**, para gerar o `.pkg` assinado.
3. Suba o arquivo como `pkgs/<slug>.pkg` neste repositório (ou coloque a URL completa em `pkg_url` no `catalogo.json`).

O botão **Abrir** já baixa dessa URL, mostra tela de carregamento e trata erro (se o `.pkg` ainda não existir, ele explica na tela).

## Como adicionar um app

**Qualquer pessoa pode contribuir com o seu app.** Dois caminhos:

- **Por Issue (mais fácil):** abra uma issue com o template **"Enviar meu app para a loja"** em https://github.com/AZULKIAROD/RokuOpenStore/issues/new/choose e preencha nome, desenvolvedor, link do projeto, licença, descrição e prints. A gente converte, assina, cataloga e credita você — seu app mantém a licença original dele.
- **Por Pull Request:** adicione você mesmo ao `catalogo.json` e ao `CREDITOS.md` e abra o PR. Detalhes em [CONTRIBUTING.md](CONTRIBUTING.md).

Para adicionar direto no catálogo:

1. Pegue um projeto Roku open-source (BrightScript/SceneGraph) e confira a licença dele.
2. Converta para ComponentLibrary e gere o `.pkg` assinado com a chave da loja (passos acima).
3. Adicione uma entrada em `catalogo.json`:

```json
{
  "nome": "Meu App",
  "slug": "meu-app",
  "categoria": "Jogos",
  "desenvolvedor": "seu-usuario-github",
  "repositorio_original": "https://github.com/seu-usuario-github/meu-app",
  "creditos": "seu-usuario-github (GitHub) — meu-app",
  "descricao": "O que o app faz.",
  "versao": "1.0.0",
  "licenca": "MIT",
  "status": "usar",
  "nota": "",
  "poster": "https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/images/apps/meu-app.jpg",
  "prints": ["https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/images/shots/meu-app-0.jpg"],
  "destaque": false,
  "pkg_url": "https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/pkgs/meu-app.pkg",
  "componente": "MainScene",
  "zip": "meu-app.zip"
}
```

4. Suba o pôster em `images/apps/<slug>.jpg`, capturas em `images/shots/<slug>-0.jpg`, `-1.jpg`... e o pacote em `pkgs/<slug>.pkg`.
5. Adicione o app ao [CREDITOS.md](CREDITOS.md) e abra um pull request. Veja [CONTRIBUTING.md](CONTRIBUTING.md).

## Estrutura do repositório

```
RokuOpenStore/
├── README.md          ← este arquivo
├── LICENSE            ← MIT (só o código da loja)
├── CREDITOS.md        ← os 95 apps: autor, repo original, licença, notas de IP
├── CONTRIBUTING.md    ← como contribuir
├── catalogo.json      ← catálogo que a loja baixa do servidor
├── loja/              ← código BrightScript/SceneGraph da loja
│   ├── manifest
│   ├── source/main.brs
│   ├── components/    ← MainScene, AppItem, FetchTask
│   └── data/
│       ├── config.json    ← URL do catálogo/base neste repositório
│       └── catalogo.json  ← catálogo embutido (fallback offline)
├── pkgs/              ← <slug>.pkg assinados (binários, via Releases)
└── images/            ← pôsteres e capturas (binários, via Releases)
```

> **Nota sobre binários:** este push inicial contém só arquivos de texto. Os `.pkg`, os `.zip` dos apps e as imagens (pôsteres/capturas/ícones/splash da loja) são binários e sobem depois, via GitHub Releases ou commit separado. O `catalogo.json` já aponta para as URLs finais em `pkgs/` e `images/`.

## Licença

O código da loja é **MIT** © AZULKIAROD — veja [LICENSE](LICENSE).
Os apps do catálogo pertencem aos seus autores e mantêm suas licenças originais — veja [CREDITOS.md](CREDITOS.md).

Roku, Roku TV e SceneGraph são marcas da Roku, Inc. Este projeto não é afiliado à Roku.

---

## Formato `.rokuapp.json` — a loja como interpretadora (sem package)

A Roku **não tem eval**: código BrightScript baixado da internet não executa, e
ComponentLibrary dinâmica exige `.pkg` assinado com a mesma chave da loja.
Então a RokuOpenStore usa um **formato próprio de app, em texto**, hospedado
neste repositório em `apps-codigo/<slug>.rokuapp.json`:

- Ao apertar **Abrir**, a loja baixa o arquivo do GitHub, **interpreta em tempo
  real** e monta a interface com nós SceneGraph de verdade
  (`CreateObject("roSGNode", ...)`): telas, foco/controle remoto, navegação,
  listas/grades, vídeo/áudio (nó `Video`), slideshow, relógio, requisições
  HTTP (JSON, M3U, RSS) e ações declarativas.
- O arquivo contém **tudo do app original como texto**: metadados, créditos,
  licença, telas/ações e os **assets binários (imagens, áudios, fontes)
  embutidos em base64**. Na TV, a loja decodifica para `tmp:/rokuapp/<slug>/`
  e usa nos nós (`uri: "asset:images/logo.png"`). Base64 infla ~33% — app com
  1 MB de imagens vira ~1,33 MB de texto.
- Se o servidor falhar, a loja usa a cópia embutida no zip
  (`data/apps/<slug>.rokuapp.json`).
- **Limite honesto:** o interpretador cobre o subconjunto declarativo abaixo,
  não BrightScript arbitrário dos zips originais. App complexo (login, DRM,
  engine de jogo próprio) precisa ser convertido para telas/ações ou continua
  listado como `formato: legado` aguardando conversão.

### Especificação (rokuapp/1)

```json
{
  "formato": "rokuapp/1",
  "nome": "Meu App", "slug": "meu-app",
  "desenvolvedor": "Você", "creditos": "Você (GitHub)", "licenca": "MIT",
  "versao": "1.0.0", "descricao": "...", "telaInicial": "home",
  "telas": [{
    "id": "home", "fundo": "#101028", "foco": "lista",
    "elementos": [
      {"tipo": "label", "id": "titulo", "x": 80, "y": 50, "w": 1700, "h": 80,
       "texto": "Meu App", "fonte": "LargeBoldSystemFont", "cor": "#FFFFFF"},
      {"tipo": "poster", "x": 80, "y": 160, "w": 400, "h": 300, "uri": "asset:images/logo.png"},
      {"tipo": "button", "id": "btn", "x": 80, "y": 500, "w": 360, "texto": "Canais",
       "acao": {"tipo": "navigate", "tela": "canais"}},
      {"tipo": "list", "id": "lista", "x": 80, "y": 220, "linhas": 7,
       "itens": [{"titulo": "Canal 1", "descricao": "ao vivo",
                  "poster": "asset:images/canal1.png",
                  "url": "https://exemplo.com/live.m3u8"}]}
    ]
  }],
  "assets": {
    "images/logo.png": {"mime": "image/png", "bytes": 1234, "b64": "iVBOR..."}
  }
}
```

**Elementos:** `label`, `rectangle`, `poster`, `button`, `list`, `grid`,
`slideshow` (`imagens`, `intervalo`), `clock`, `video`, `fetchText`
(`url`, `caminho`, `modelo` com `{valor}`), `fetchList` (JSON: `caminho`,
`campoTitulo/Descricao/Poster/Url`), `fetchM3u`, `fetchRss` (podcast),
`tictactoe`, `calculator`.
**Ações:** `navigate` (`tela`), `back`, `openVideo`/`openAudio` (`url`,
`titulo`), `alert` (`texto`), `setText` (`id`, `texto`).
Item de lista/grade com `url` abre o vídeo/áudio direto; com `acao`, executa a ação.


### Idiomas (i18n): English / Português / Español

A loja abre em **inglês por padrão**. No botão **Language** no topo (ou tecla
Info) dá para escolher **English, Português ou Español** — a escolha fica
salva no registry da TV e vale para a loja inteira e para os subapps.

Num `.rokuapp.json`, declare os idiomas e traduza os textos de um destes jeitos:

```json
{
  "idiomas": {"padrao": "en", "suportados": ["en", "pt", "es"],
              "textos": {"canais": {"en": "Channels", "pt": "Canais", "es": "Canales"}}},
  "descricao": {"en": "Live TV channels", "pt": "Canais de TV ao vivo", "es": "Canales de TV en vivo"},
  "telas": [{"id": "home", "elementos": [
    {"tipo": "button", "texto": "@canais", "acao": {"tipo": "navigate", "tela": "canais"}},
    {"tipo": "label", "texto": {"en": "Welcome", "pt": "Bem-vindo", "es": "Bienvenido"}}
  ]}]
}
```

- Qualquer campo de texto exibido (`texto`, `titulo`, `descricao`, `botao`,
  `exemplo`, `modelo`, `nome`...) aceita **string** (vale para todos),
  **objeto `{"en","pt","es"}`** ou **`"@chave"`** de `idiomas.textos`.
- Fallback: idioma escolhido → `en` → `pt` → `es`. Nome próprio, título de
  filme/canal e código podem ficar string única.
- O interpretador passa o idioma ao app: `{idioma}` e `{lang}` funcionam em
  textos e URLs (ex.: `https://exemplo.com/feed?lang={idioma}`).
- No `catalogo.json`, `nome`/`descricao`/`nota` também aceitam objeto
  `{"en","pt","es"}`; a busca encontra o app em qualquer idioma.
- Contribuidor: envie o app já com os 3 idiomas se puder; se só tiver um,
  declare em `idiomas.suportados` — o resto cai no fallback.

### Converter um app original

```bash
python3 ferramentas/converter.py app-original.zip receita.json apps-codigo/meu-app.rokuapp.json
```

A receita é o `.rokuapp.json` sem os assets (telas/ações + lista de assets a
embutir, ou `"assets": "todos"`). O conversor embute os binários em base64 e
registra o inventário de arquivos originais. Depois adicione a entrada no
`catalogo.json` com `"formato": "rokuapp"` e
`"codigo_url": "https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/apps-codigo/meu-app.rokuapp.json"`.

**Contribuidores:** envie seu app já nesse formato por Issue (template
"Enviar meu app") ou PR com o arquivo em `apps-codigo/` — sem package, sem
assinatura, a loja interpreta direto do GitHub.
