<p align="center">
  <img src="docs/prints/icone.png" width="128" height="128" alt="Ícone do Log Pose: esfera de vidro com a agulha">
</p>

<h1 align="center">Log Pose</h1>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white" alt="macOS 14 ou mais novo">
  <img src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white" alt="Swift 5">
  <img src="https://img.shields.io/badge/licen%C3%A7a-MIT-3DA639" alt="Licença MIT">
  <img src="https://img.shields.io/badge/vers%C3%A3o-v1.1.0-FF6A1A" alt="Versão v1.1.0">
</p>

<p align="center"><strong>Um painel nativo e leve para ficar de olho no seu Mac, direto da barra de menus.</strong></p>

## Prints

<p align="center">
  <img src="docs/prints/10-painel-escuro.png" alt="Visão geral no tema Escuro: CPU, memória, disco, bateria e gráficos">
</p>

| Vidro escuro | Liquid Glass (segue o claro/escuro do macOS) |
| --- | --- |
| ![Tema Vidro escuro](docs/prints/11-tema-vidro-escuro.png) | ![Tema Liquid Glass](docs/prints/12-tema-liquid-glass.png) |

Escolha a cor principal em **Ajustes** (⌘,), com prévia ao vivo. Na análise e na limpeza, a barra de cada item carrega na sua vez, e as versões novas chegam com as notas:

| Cor principal | Atualização disponível |
| --- | --- |
| ![Ajustes com o seletor de cor principal e a prévia](docs/prints/13-ajustes-cor-principal.png) | ![Janela de versão nova com as notas](docs/prints/16-atualizacao-disponivel.png) |

![Barras dos itens carregando uma por vez na análise](docs/prints/14-analise-barra-progresso.png)

![Barras dos itens carregando uma por vez na limpeza](docs/prints/15-limpeza-barra-progresso.png)

Na primeira abertura, um passo a passo explica e pede cada permissão:

| Boas-vindas | Uma permissão por vez | Resumo |
| --- | --- | --- |
| ![Boas-vindas](docs/prints/01-boas-vindas.png) | ![Permissão de automação do Finder](docs/prints/04-permissao-automacao.png) | ![Resumo das permissões](docs/prints/07-pronto.png) |

<details>
<summary>Mais prints: todos os passos e a tela de Novidades</summary>

| | |
| --- | --- |
| ![Abrir ao iniciar o Mac](docs/prints/02-permissao-login.png) | ![Notificações](docs/prints/03-permissao-notificacoes.png) |
| ![Pedido do macOS para controlar o Finder](docs/prints/05-pedido-automacao-do-sistema.png) | ![Acesso Total ao Disco](docs/prints/06-permissao-disco.png) |
| ![Novidades da versão](docs/prints/08-novidades.png) | |

</details>

## Recursos

- **Visão geral:** CPU (total e por núcleo, com gráfico dos últimos minutos), memória e pressão, disco, bateria (saúde e ciclos), rede e swap.
- **Barra de menus:** resumo com medidores, ejetar discos externos e atalhos para cada tela.
- **Ilha no notch:** pílula discreta com a CPU que abre com os números ao passar o mouse (opcional).
- **Processos:** agrupados por app, com encerrar; apps e processos do sistema ficam protegidos.
- **Armazenamento:** o que ocupa espaço na pasta pessoal, em Library e os arquivos grandes.
- **Limpeza:** caches, logs, instaladores e duplicados em Downloads, caches de desenvolvimento (npm, pip, Homebrew, Xcode, Docker, modelos de IA) e Lixeira. Nada sai sem confirmação, e arquivos vão para a Lixeira quando dá.
- **Inicialização e manutenção:** agentes que abrem com o Mac, cache do Quick Look, recarregar a Dock e apelido do computador.
- **Alertas:** CPU alta, memória apertada, pouco disco e bateria baixa na Central de Notificações, sem repetir o mesmo aviso.
- **Modo cafeína:** mantém o Mac e a tela acordados por um tempo ou até desligar.
- **Temas:** Escuro, Vidro escuro e Liquid Glass.
- **Cor principal:** qualquer cor do espectro em Ajustes (⌘,), aplicada no app inteiro. Textos e tons se ajustam para continuar legíveis nos três temas.
- **Progresso item por item:** na análise e na limpeza, cada item é processado na sua vez e a barra de segmentos dele carrega, acendendo um segmento por vez com um brilho leve no que está acendendo. Com "Reduzir movimento" ligado, os segmentos acendem sem o brilho.
- **Atualizações automáticas:** o app avisa quando há versão nova, mostra as notas e instala com um clique (Sparkle).
- **Novidades:** depois de cada atualização, o app mostra o que mudou.

## Requisitos

- macOS 14 (Sonoma) ou mais novo, em Apple Silicon ou Intel.
- Para compilar: **Xcode** ou as **Command Line Tools** da Apple (mais leves), e internet na primeira vez (o SwiftPM baixa o [Sparkle](https://sparkle-project.org)). Para instalar só as ferramentas:

  ```sh
  xcode-select --install
  ```

## Instalação

```sh
git clone https://github.com/marcosaquinojr/log-pose.git log-pose
cd log-pose
./install.sh
open /Applications/LogPose.app
```

O `install.sh` confere os requisitos, compila o código com o SwiftPM e copia o app para `/Applications/LogPose.app`. A primeira vez leva alguns minutos (baixa o Sparkle); as seguintes, menos de um minuto. Sem conta de administrador, instale na sua pasta: `DEST=~/Applications ./install.sh`.

Também dá para baixar o `LogPose-<versão>.zip` pronto na página de [Releases](https://github.com/marcosaquinojr/log-pose/releases), descompactar e arrastar o app para Aplicativos. Veja o aviso da primeira abertura logo abaixo.

## Permissões e Gatekeeper

### Quando o macOS pedir permissões

Na primeira abertura, o Log Pose pede, uma de cada vez, as permissões que usa. Todas são opcionais: dá para pular qualquer uma e liberar depois em **Log Pose › Permissões…**.

| Permissão | Para quê | Onde fica |
| --- | --- | --- |
| Abrir ao iniciar o Mac | Deixar o Log Pose na barra de menus desde o login. | Ajustes do Sistema › Geral › Itens de Início |
| Notificações | Alertas de CPU, memória, disco e bateria. | Ajustes do Sistema › Notificações › Log Pose |
| Automação do Finder | Esvaziar a Lixeira pela tela de Limpeza. | Privacidade e Segurança › Automação |
| Acesso Total ao Disco | Medir pastas protegidas no Armazenamento sem pedidos repetidos. | Privacidade e Segurança › Acesso Total ao Disco |

Quando aparecer um diálogo do sistema (por exemplo, *"LogPose" quer acesso para controlar "Finder"*), clique em **Permitir** se quiser o recurso. Se recusou e mudou de ideia, o botão **Abrir Ajustes** de cada passo leva ao painel certo. Como a assinatura é local, o macOS pode pedir as permissões de novo depois de reinstalar.

### Aviso do Gatekeeper

O Log Pose não é assinado com conta de desenvolvedor da Apple nem notarizado: tem só uma assinatura local (ad hoc). Compilado no seu próprio Mac pelo `install.sh`, ele normalmente abre direto. Baixado pronto dos Releases, o macOS bloqueia a primeira abertura com um aviso de que o app "não pode ser aberto" ou é de "desenvolvedor não identificado". Para liberar:

1. Tente abrir o `LogPose.app` uma vez e feche o aviso.
2. Vá em **Ajustes do Sistema › Privacidade e Segurança**, role até o aviso sobre o Log Pose e clique em **Abrir Mesmo Assim**.
3. Confirme com a senha do Mac. Das próximas vezes ele abre direto.

Só faça isso com uma cópia baixada deste repositório ou compilada por você a partir deste código.

## Atualizar

As versões novas chegam sozinhas pelo [Sparkle](https://sparkle-project.org):

- O app consulta o feed `appcast.xml` publicado nos [Releases](https://github.com/marcosaquinojr/log-pose/releases) deste repositório. Na segunda abertura, ele pergunta se pode procurar atualizações sozinho; depois, dá para mudar em **Ajustes › Atualizações** (uma vez por dia).
- Para procurar na hora, use **Log Pose › Procurar atualizações…**.
- Quando há versão nova, a janela mostra as notas da versão e instala com um clique. Cada pacote é assinado com uma chave EdDSA: o app só instala o que bate com a chave pública embutida nele.

Se preferir compilar, atualize pelo código:

```sh
cd log-pose
git pull
./install.sh
```

Na primeira abertura depois da atualização, a tela de Novidades mostra o que mudou.

## Desinstalar

1. Feche o Log Pose (barra de menus › **Sair**).
2. Tire dos Itens de Início: desligue **Log Pose ao iniciar** em Inicialização, ou em **Ajustes do Sistema › Geral › Itens de Início**.
3. Apague o app, os dados e as permissões:

```sh
rm -rf /Applications/LogPose.app
rm -rf ~/Library/Application\ Support/Log\ Pose
defaults delete io.github.logpose.app
tccutil reset All io.github.logpose.app
```

## Privacidade

Tudo é local. O Log Pose lê as informações do próprio Mac (pelas APIs do sistema e por ferramentas como `ps` e `du`) e guarda os resultados só em `~/Library/Application Support/Log Pose` e nas preferências do app. Ele não tem servidor, conta, nuvem, telemetria nem análise de uso, e **nenhum dado do seu Mac sai dele**. Também não abre portas de rede.

A única conexão é a busca por atualizações: o app baixa o `appcast.xml` dos Releases do GitHub (e o pacote, se você aceitar instalar). Só acontece se você permitir ou clicar em **Procurar atualizações…**, e o envio do perfil do sistema do Sparkle fica desligado.

## Changelog

As mudanças de cada versão estão no [CHANGELOG.md](CHANGELOG.md).

## Desenvolvimento

- `./test.sh` roda os testes (primeira abertura, Novidades e contraste da cor principal).
- O build usa o SwiftPM (`Package.swift`); o `install.sh` chama `swift build -c release` e monta o `.app` com o `Sparkle.framework` em `Contents/Frameworks`.
- `scripts/publicar-versao.sh` prepara uma versão em `dist/`: monta o app, gera o `.zip`, assina com EdDSA e escreve o `appcast.xml` com as notas do CHANGELOG. Ele **não publica nada**; no fim mostra os comandos de tag e de `gh release` para rodar à mão.
- A chave privada EdDSA fica só no Keychain de quem publica (conta `log-pose`, criada com `generate_keys --account log-pose` das ferramentas do Sparkle em `.build/artifacts/sparkle/Sparkle/bin`). Ela nunca vai para o repositório; no `install.sh` fica só a chave pública.
- `icon/gerar.sh` regera o ícone a partir do desenho em código (`icon/desenhar-icone.swift`).
- A versão fica em `install.sh` (`VERSION` e `BUILD_NUMBER`, que o Sparkle compara e precisa subir a cada versão publicada), e cada versão precisa de uma seção no `CHANGELOG.md` (o teste confere).

## Licença

[MIT](LICENSE). O [Sparkle](https://github.com/sparkle-project/Sparkle) é distribuído sob a licença MIT dele. As fontes em `Resources/Fonts` (Inter, Red Hat Display, Red Hat Mono e Doto) são da SIL Open Font License 1.1, com as licenças na mesma pasta.

## Autor

Criado por **Marcos Aquino**: [LinkedIn](https://www.linkedin.com/in/marcosaquinojr/).

## Créditos

O nome e o ícone são inspirados na bússola de vidro de *One Piece*, de Eiichiro Oda. Este é um projeto de fã, sem afiliação com os detentores da obra, e não usa arte oficial: o ícone foi desenhado do zero, em código.
