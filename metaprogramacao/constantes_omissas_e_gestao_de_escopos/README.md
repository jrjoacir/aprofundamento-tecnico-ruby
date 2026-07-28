## Módulo 2: Constantes Omissas e Gestão de Escopos (`const_missing` e `Binding`)

## 📑 Capítulo 1: `const_missing` (O Segredo do Autoloading)

### O Conceito

Em Ruby, toda constante (qualquer nome que comece com uma letra maiúscula, incluindo nomes de classes e módulos) passa por um processo rigoroso de busca na árvore de escopos da linguagem.

Quando você escreve `MinhaClasse.new`, o Ruby tenta resolver onde `MinhaClasse` está definida. Se ele varrer todos os namespaces ativos e não encontrar nada, ele dispara um método de gancho (*hook*) chamado `const_missing` no módulo ou classe pai onde a busca começou.

Ao reescrever o `const_missing`, nós podemos interceptar a ausência de uma classe e, de forma preguiçosa (*lazy*), carregá-la em tempo de execução, ou até mesmo criar uma classe fictícia sob demanda.

### 💻 Exemplo Prático (Ruby Puro): O Carregador de Plugins sob Demanda

Imagine que seu sistema aceita plugins que vivem em uma pasta específica. Em vez de dar `require` em dezenas de arquivos de plugins no boot (o que deixaria a inicialização lenta), nós podemos carregá-los **apenas quando alguém tentar usar a classe correspondente**:

```ruby
module CentralDePlugins
  # Este método é disparado quando alguém chama, por exemplo, CentralDePlugins::GeradorPDF
  # mas a classe GeradorPDF ainda não foi definida.
  def self.const_missing(nome_constante)
    puts "🔍 Buscando arquivo para a constante fantasma: #{nome_constante}"
    
    # Transforma 'GeradorPDF' em 'gerador_pdf'
    nome_arquivo = nome_constante.to_s.gsub(/([a-z])([A-Z])/, '\1_\2').downcase
    caminho_simulado = "./plugins/#{nome_arquivo}.rb"

    puts "📂 Executando 'require' fictício para: #{caminho_simulado}"
    
    # Aqui simularíamos o carregamento real do arquivo. 
    # Para o exemplo funcionar em Ruby puro, nós definimos a classe manualmente na memória:
    classe_carregada = Object.const_set(nome_constante, Class.new {
      def executar
        "Plugin executado com sucesso!"
      end
    })

    # Retornamos a classe para o Ruby continuar a execução como se nada tivesse acontecido
    classe_carregada
  end
end

# CentralDePlugins::GeradorPDF não existe na memória ainda!
plugin = CentralDePlugins::GeradorPDF.new 
# Saída:
# 🔍 Buscando arquivo para a constante fantasma: GeradorPDF
# 📂 Executando 'require' fictício para: ./plugins/gerador_pdf.rb

puts plugin.executar
# Saída: Plugin executado com sucesso!

```

### ⚖️ Prós & Contras do `const_missing`

#### Prós:

- **Autoloading Inteligente:** É a base do funcionamento de engines de carregamento moderno como o *Zeitwerk* (usado pelo Rails). Permite que o sistema inicialize quase instantaneamente, pois o código só é lido do disco à medida que é referenciado.
- **Mocks e Stubs Fluídos:** Facilita a criação de ambientes de testes dinâmicos onde classes externas que ainda não foram desenvolvidas podem ser simuladas dinamicamente.

#### Contras:

- **Erros de Digitação Ocultos:** Se você implementar mal o `const_missing`, um erro de digitação de uma classe legítima (ex: digitar `Userr` em vez de `User`) pode disparar comportamentos inesperados ou loops infinitos de carregamento em vez de um `NameError` limpo.
- **Rastreabilidade Indireta:** Fica difícil para um desenvolvedor entender de onde veio uma classe se ela é injetada dinamicamente via resolução de constantes ausentes.

### ✏️ Exercício de Fixação 1

Crie um módulo chamado `MockAutomatico`. Se qualquer código tentar chamar uma constante inexistente dentro dele (ex: `MockAutomatico::ServicoDePagamento`), o módulo deve criar dinamicamente uma classe com esse nome e retornar um objeto que responde a qualquer método retornando a mensagem `"Mocked!"`.

*Dica: Você precisará combinar* `const_missing` *com* `method_missing`*!*

```ruby
module MockAutomatico
  def self.const_missing(nome_constante)
    # Criamos uma classe anônima com comportamento mockado genérico
    classe_mock = Class.new do
      def method_missing(nome_metodo, *args, &block)
        "Mocked!"
      end

      def respond_to_missing?(nome_metodo, incluir_privado = false)
        true
      end
    end

    # Registramos essa classe no namespace de MockAutomatico
    const_set(nome_constante, classe_mock)
  end
end

servico = MockAutomatico::GatewayPagamento.new
puts servico.processar_cartao # Saída: Mocked!
puts servico.estornar         # Saída: Mocked!

```

## 📑 Capítulo 2: `Binding` (A Cápsula do Tempo do Ruby)

### O Conceito

Um objeto `Binding` é uma instância da classe `Binding` do Ruby. Ele encapsula o **contexto de execução exato** de uma linha de código.

Imagine que você tira uma "foto" instantânea do estado da memória do Ruby. Esse objeto retém:

- Todas as variáveis locais criadas até ali.
- O valor de `self`.
- O escopo de blocos e métodos disponíveis.

O Ruby nos fornece o método privado `Kernel#binding` para capturar esse contexto. Quando você passa esse objeto para outro lugar, você está dando a esse outro local o poder de "ler" e "escrever" variáveis privadas da sua classe, além de executar códigos sob aquele escopo usando o método `eval`.

### 💻 Exemplo Prático (Ruby Puro): O Motor de Templates (ERB Simplificado)

Como o Rails faz para que as suas views HTML consigam acessar as variáveis que você declarou dentro do seu Controller? Ele captura o `binding` do controller e passa para a View.

Vamos criar nossa própria mini-view engine em Ruby puro:

```ruby
class MeuController
  def initialize
    @usuario = "Thiago"
    @permissao = "Sênior"
  end

  def renderizar
    # Variáveis locais que também serão capturadas pelo binding
    versao = "2.6.0"
    
    # Capturamos a "cápsula do tempo" deste exato escopo
    capsula = binding

    template = "Olá {{ @usuario }}, seu cargo é {{ @permissao }}. Sistema na versão {{ versao }}."
    
    MotorDeTemplate.render(template, capsula)
  end
end

class MotorDeTemplate
  def self.render(texto, contexto_binding)
    # Procuramos por trechos entre {{ }} e avaliamos o código dentro do binding recebido
    texto.gsub(/\{\{(.+?)\}\}/) do
      codigo_ruby = $1.strip
      
      # Executa o código de fora DENTRO do escopo fechado do controller!
      contexto_binding.eval(codigo_ruby)
    end
  end
end

controller = MeuController.new
puts controller.renderizar
# Saída: Olá Thiago, seu cargo é Sênior. Sistema na versão 2.6.0.

```

### ⚖️ Prós & Contras do `Binding`

#### Prós:

- **Isolamento de Contexto:** Perfeito para construir geradores de código, motores de templates ou injetores de dependência robustos.
- **Ferramenta de Debug Imbatível:** É a engrenagem que permite que o `binding.irb` congele a execução do programa no terminal e abra um console interativo com acesso a todas as suas variáveis locais do momento do congelamento.

#### Contras:

- **☠️ Risco Catastrófico de Segurança (**`eval`**):** Se você usar `binding.eval` com dados que vieram de inputs de usuários (ex: query params de uma requisição HTTP), um invasor pode passar um código malicioso como `"system('rm -rf /')"` e destruir seu servidor.
- **Quebra de Encapsulamento:** Permite que código externo acesse, altere e manipule o estado interno privado de uma classe, quebrando o princípio de proteção de dados da Orientação a Objetos.
- **Retenção de Memória:** Como o `Binding` retém referências a tudo o que estava no escopo, guardá-lo em variáveis globais impede que o Garbage Collector limpe aquelas variáveis locais, podendo causar vazamento de memória.

### ✏️ Exercício de Fixação 2

Crie uma classe chamada `EspiaoDeEscopo`. Ela deve possuir um método `capturar` que recebe um `Binding` externo e um método `exibir_variavel(nome)` que consegue extrair o valor de qualquer variável local que pertencia ao escopo capturado.

```ruby
class EspiaoDeEscopo
  def capturar(contexto_binding)
    @contexto = contexto_binding
  end

  def exibir_variavel(nome)
    # O eval consegue extrair o valor da variável de dentro do binding
    @contexto.eval(nome.to_s)
  rescue NameError
    "Variável '#{nome}' não encontrada no escopo espiado."
  end
end

espiao = EspiaoDeEscopo.new

# Criando um escopo qualquer
def criar_escopo_secreto(espiao)
  senha_secreta = "Ruby2026!"
  espiao.capturar(binding)
end

criar_escopo_secreto(espiao)

# O espião lê a variável local que só existia dentro do método acima!
puts espiao.exibir_variavel(:senha_secreta) # Saída: Ruby2026!
puts espiao.exibir_variavel(:outra_coisa)    # Saída: Variável 'outra_coisa' não encontrada...

```

## 🏆 Desafio Final do Módulo: O Motor de Expressões Seguras

Chegou a hora de provar que você sabe usar metaprogramação com responsabilidade, sabendo quando impor limites à "magia".

**O Problema de Engenharia:** Você foi encarregado de criar um motor de avaliação de fórmulas matemáticas dinâmicas inseridas por usuários administradores. Exemplo de fórmula que o usuário pode escrever no painel administrativo:

`"subtotal * IMPOSTO_SP"`

**Requisitos:**

1. Você deve criar uma classe chamada `AvaliadorDeFormulas`.
2. Ela deve receber um hash de variáveis de contexto no inicializador (ex: `{ subtotal: 100 }`).
3. O avaliador deve rodar a fórmula usando um `Binding` isolado para garantir que o código executado não consiga ler variáveis do sistema ou acessar métodos perigosos globais.
4. Caso o usuário referencie uma constante que não existe na fórmula (ex: `IMPOSTO_SP`), o seu sistema deve capturar isso via `const_missing` dentro do escopo isolado, buscar se existe um valor de substituição padrão cadastrado em um dicionário de taxas e injetar o valor automaticamente na fórmula.
5. **Segurança Máxima:** Você deve impedir que fórmulas contendo palavras perigosas ou caracteres não permitidos (como `system`, `Kernel`, `eval`, `send`, `destroy`) sejam executadas, lançando uma exceção customizada `SecurityError`.

## 🔗 Links de Referência para Aprofundamento

- **Zeitwerk Gem (Autoloading do Rails):** [Zeitwerk no GitHub](https://github.com/fxn/zeitwerk) — Leia a documentação técnica para entender como o Rails moderno aboliu o uso de `require` manipulando constantes dinâmicas de forma incrivelmente otimizada.
- **Documentação Oficial Ruby:** [Class Binding](https://ruby-doc.org/core-3.0.3/Binding.html) — Entenda os métodos fundamentais disponíveis no objeto de escopo.
- **OWASP Ruby Security Guide:** [Evitando injeções com eval](https://cheatsheetseries.owasp.org/cheatsheets/OS_Command_Injection_Defense_Cheat_Sheet.html) — Diretrizes de segurança cibernética para engenheiros sobre como mitigar riscos de segurança ao avaliar códigos dinâmicos.

