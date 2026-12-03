# Log Pose

Um painel nativo do seu Mac, feito em SwiftUI. Mostra CPU, memória, disco, bateria e rede, lista os processos, mede o que ocupa espaço, limpa caches com confirmação e deixa um resumo na barra de menus.

O Log Pose monitora **só o próprio Mac**. Ele não tem servidor, conta nem nuvem: nada sai do seu computador.

![Primeira abertura](docs/prints/01-boas-vindas.png)

## Requisitos

- macOS 14 (Sonoma) ou mais novo, em Apple Silicon ou Intel.
- Ferramentas de linha de comando da Apple (ou o Xcode). Para instalar só as ferramentas:

  ```sh
  xcode-select --install
  ```

## Instalar

```sh
git clone <endereço-deste-repositório> log-pose
cd log-pose
./install.sh
open /Applications/LogPose.app
```

O `install.sh` confere os requisitos, compila o código e copia o app para `/Applications/LogPose.app`. Leva menos de um minuto. Sem conta de administrador, instale na sua pasta: `DEST=~/Applications ./install.sh`.

Para atualizar, baixe a versão nova (`git pull`) e rode `./install.sh` de novo. Na primeira abertura depois da atualização, o app mostra as Novidades da versão (tiradas do [CHANGELOG.md](CHANGELOG.md)).

## Aviso do Gatekeeper

O Log Pose não é assinado com conta de desenvolvedor da Apple nem notarizado: o `install.sh` faz só uma assinatura local (ad hoc). Como o app é compilado no seu próprio Mac, normalmente ele abre direto. Se o macOS disser que o app "não pode ser aberto" ou é de "desenvolvedor não identificado":

1. Clique com o botão direito em `LogPose.app` (em Aplicativos) e escolha **Abrir**, depois **Abrir** de novo; ou
2. Vá em **Ajustes do Sistema › Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.

Só faça isso com uma cópia que você mesmo compilou a partir deste código.

## Primeira abertura

Um passo a passo pede, uma de cada vez, as permissões que o app usa. Todas são opcionais: dá para pular e liberar depois em **Log Pose › Permissões…**.

| Permissão | Para quê |
| --- | --- |
| Abrir ao iniciar o Mac | Deixa o Log Pose na barra de menus desde o login (Itens de Início, via SMAppService). |
| Notificações | Alertas de CPU alta, memória apertada, pouco disco e bateria baixa. |
| Automação do Finder | Esvaziar a Lixeira pela tela de Limpeza. |
| Acesso Total ao Disco | Medir pastas protegidas no Armazenamento sem pedidos repetidos. |

Como a assinatura é local, o macOS pode pedir as permissões de novo depois de reinstalar.

<p>
  <img src="docs/prints/04-permissao-automacao.png" width="49%" alt="Passo da automação do Finder">
  <img src="docs/prints/07-pronto.png" width="49%" alt="Resumo das permissões">
</p>

## Desinstalar

1. Feche o Log Pose (barra de menus › Sair).
2. Tire dos Itens de Início: desligue **Log Pose ao iniciar** em Inicialização, ou em **Ajustes do Sistema › Geral › Itens de Início**.
3. Apague o app e os dados:

```sh
rm -rf /Applications/LogPose.app
rm -rf ~/Library/Application\ Support/Log\ Pose
defaults delete io.github.logpose.app
tccutil reset All io.github.logpose.app
```

## Desenvolvimento

- `./test.sh` roda os testes (primeira abertura e Novidades).
- `icon/gerar.sh` regera o ícone a partir do desenho em código (`icon/desenhar-icone.swift`).
- A versão fica em `install.sh` (`VERSION`) e cada versão precisa de uma seção no `CHANGELOG.md` (o teste confere).

## Licença

[MIT](LICENSE). As fontes em `Resources/Fonts` (Inter, Red Hat Display, Red Hat Mono e Doto) são da SIL Open Font License 1.1; as licenças estão na mesma pasta.

O nome e o ícone homenageiam a bússola de vidro de *One Piece*. O ícone foi desenhado do zero, em código, sem arte oficial. Este projeto não tem ligação com os detentores da obra.
