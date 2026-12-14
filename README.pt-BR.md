# KDE Layout Switch

[English](README.md) · Português · [Español](README.es.md)

![A janela Panel Layout com os quatro layouts, sobre uma área de trabalho com o layout Moderno](assets/screenshot.webp)

Troque os painéis do seu KDE Plasma 6 com um clique. Escolha um de 4 layouts prontos, aplique, e volte para os seus painéis quando quiser. Você também pode exportar seus painéis para um arquivo e importar layouts que outras pessoas compartilharam.

## Instalação

Você precisa do KDE Plasma 6 (Plasma 5 não funciona). Sem root.

```sh
git clone https://github.com/dmpmuniz/kde-layout-switch.git
cd kde-layout-switch
./install.sh
```

Depois abra **Panel Layout** no menu de aplicativos, escolha um layout e clique em **Aplicar**. **Restaurar** traz seus painéis de volta.

Para atualizar, rode `git pull` e `./install.sh` de novo. Para remover, rode `./install.sh --uninstall` (mantém seus backups) ou `./install.sh --purge` (apaga os backups também).

## Os layouts

| Nome | O que você recebe |
|---|---|
| **Moderno** | Barra no topo e um dock flutuante embaixo. Inspirado no GNOME. |
| **Clássico** | Um painel embaixo. |
| **Dock lateral** | Barra no topo e um dock na esquerda, com lançador em tela cheia. Inspirado no Ubuntu. |
| **Compacto** | Um painel fino no topo. |

Só os painéis e seus widgets mudam. Tema, ícones, cores, papel de parede e widgets da área de trabalho continuam como estão.

## Compartilhe seu layout

- **Exportar** salva seus painéis atuais em um arquivo `.json`. Mande para quem quiser.
- **Importar** adiciona um arquivo compartilhado como um novo cartão. Selecione e clique em **Aplicar**.

O arquivo só tem a disposição dos painéis, nunca dados pessoais como nome de usuário, caminhos de arquivos ou papel de parede. É só dado: nunca é executado.

## Bom saber

- **Aplicar substitui todos os seus painéis, em todas as telas.** Restaurar traz de volta. O Plasma não reinicia, então os apps abertos continuam abertos.
- A janela segue o idioma do sistema: inglês, português, espanhol, alemão ou francês. Os textos em espanhol, alemão e francês foram traduzidos com IA e ainda não foram revisados por falantes nativos; correções são bem-vindas em [translations.js](plasmoid/contents/ui/translations.js).
- Testado no Fedora 45 e no Debian 13 (Plasma 6.3). Outras distros com Plasma 6 devem funcionar, mas não foram testadas. Se algo quebrar, abra uma issue.

## Linha de comando

```sh
kde-layout-switch                  # abre a janela
kde-layout-switch --list           # lista os layouts
kde-layout-switch modern-dock      # aplica um
kde-layout-switch --restore        # desfaz a última mudança
```

A referência completa, com cada layout em detalhe, está em [DETAILS.md](DETAILS.md) (em inglês).

## Licença

GPL-2.0. Veja [LICENSE](LICENSE).
