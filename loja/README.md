# Roku Open Store
Loja open-source de apps/jogos para Roku TV. Um único .zip sideloaded (contorna o limite de 1 app do developer mode): a loja busca o catálogo no servidor (GitHub) e abre os apps via ComponentLibrary.

## Idioma / Language
A loja abre em inglês por padrão. Botão **Language** no topo (ou tecla Info): English / Português / Español, salvo no registry da TV e aplicado aos subapps.

## Instalar (1 zip só)
1. Ative o Developer Mode: Home x3, Up x2, Direita, Esquerda, Direita, Esquerda, Direita. Anote o IP e crie a senha.
2. No PC (mesma rede), abra http://<IP-da-TV>, login `rokudev` + sua senha.
3. Upload de `RokuOpenStore.zip` > Install. A loja abre na TV.

## Servidor / GitHub
- Já configurado em `data/config.json` (`catalogo_url` e `base_url`) para o repositório oficial:
  `https://raw.githubusercontent.com/AZULKIAROD/RokuOpenStore/main/catalogo.json`
- Publique no repositório: `catalogo.json` (mesmo formato de `data/catalogo.json`), imagens e a pasta `pkgs/`.
- Sem servidor, a loja usa o catálogo embutido (95 apps) automaticamente.

## Abrir apps — requisito real (importante)
ComponentLibrary NÃO roda um .zip de canal comum. Cada app precisa ser convertido em biblioteca SceneGraph e empacotado como **.pkg assinado com a MESMA chave** do canal da loja:
1. Transforme o app em component library (manifest com `sg_component_libs_provided=<slug>`, cena principal exportada, ex. `MainScene`).
2. Sideload da biblioteca numa TV em developer mode e use **Package** no instalador com a sua chave de desenvolvedor para gerar o `.pkg` assinado.
3. Suba como `pkgs/<slug>.pkg` no GitHub (ou ponha a URL completa em `pkg_url` no catálogo).
O botão "Abrir" já baixa dessa URL, mostra carregamento e trata erro.

## Catálogo
95 apps: 74 originais + 20 de IP de terceiros (marcados `status: terceiros` com a nota de IP/marca na ficha) + IPTV Smarters Pro 3.0.0. Confira licenças antes de distribuir publicamente.
