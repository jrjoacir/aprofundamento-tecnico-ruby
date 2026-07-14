# Criação e Captura Dinâmica de Métodos

A metaprogramação em Ruby permite que o código se adapte, mude de forma e até "escreva a si mesmo" enquanto a aplicação está rodando. No entanto, com grandes poderes vêm grandes dores de cabeça se você não entender as engrenagens por trás da cortina.

Neste módulo, estudaremos as duas ferramentas mais importantes para a manipulação dinâmica de comportamento: define_method (geração proativa) e method_missing (geração reativa).

## 📑 Capítulo 1: `define_method` (A Geração Proativa no Boot)

### O Conceito

O `define_method` é um método privado da classe `Module`. Ele permite que você crie um método na memória em tempo de execução, passando o nome do método desejado (como string ou símbolo) e um bloco de código que representa o corpo desse método.

Diferente de usar `def`, que é uma palavra-chave estática de sintaxe, o `define_method` é dinâmico. A sua maior vantagem é o comportamento de `Closure` (Fechamento): o bloco de código retém o escopo de variáveis locais que existiam no momento e local em que ele foi definido.

**💻 Exemplo Prático (Ruby Puro): O Conversor de Medidas**

Imagine que precisamos de uma classe para converter metros em várias outras unidades. Escrever um método para cada conversão é repetitivo e propenso a erros de digitação.

```ruby
class ConversorDeMetros
  # Nosso dicionário de fatores de conversão
  CONVERSOES = {
    para_centimetros: 100.0,
    para_milimetros: 1000.0,
    para_polegadas: 39.3701,
    para_pes: 3.28084
  }

  CONVERSOES.each do |nome_metodo, fator|
    # Criamos o método dinamicamente na inicialização da classe
    define_method(nome_metodo) do |valor_em_metros|
      # 'fator' é capturado pelo escopo do bloco (Closure)
      valor_em_metros * fator
    end
  end
end

conversor = ConversorDeMetros.new
puts conversor.para_centimetros(5) # Saída: 500.0
puts conversor.para_pes(10)        # Saída: 32.8084
```

### ⚖️ Prós e Contras do `define_method`

#### 👍🏾 Prós

- **Alta Performance em Execução:** Uma vez que a classe é carregada, os métodos passam a existir fisicamente na memória. Chamá-los é tão rápido quanto chamar um método definido com `def`.

- **Zero Duplicação de Código (DRY):** Ideal para criar famílias de métodos que variam apenas por um fator ou parâmetro interno.

- **Escopo Limpo (Closures):** Você pode injetar variáveis do momento da definição diretamente dentro do corpo do método.

#### 👎🏾 Contras:

- **Compromete a Rastreabilidade (Greppability):** Se um desenvolvedor buscar por `def para_centimetros` no projeto para corrigir um bug, não encontrará nada. O código torna-se "invisível" para ferramentas de busca estática do editor.

- **Custo de Inicialização (Boot Time):** Se você carregar milhares de métodos dinâmicos via `define_method` no boot da aplicação, a inicialização do sistema ficará sensivelmente mais lenta e o consumo de memória RAM aumentará.

### ✏️ Exercício de Fixação 1

Crie uma classe chamada `ValidadorDeDados` que receba um Hash de formatos em uma constante e gere dinamicamente métodos como `validar_email?`, `validar_telefone?` e `validar_cep?`.

_Dica: Use expressões regulares simples (`Regexp`) no Hash._

```ruby
class ValidadorDeDados
  FORMATOS = {
    email: /\A[\w+\-.]+@[a-z\d\-.]+\.[a-z]+\z/i,
    telefone: /\A\d{10,11}\z/,
    cep: /\A\d{5}-\d{3}\z/
  }

  FORMATOS.each do |nome_campo, regex|
    define_method("validar_#{nome_campo}?") do |valor|
      !!(valor =~ regex)
    end
  end
end

validador = ValidadorDeDados.new
puts validador.validar_email?("teste@email.com") # true
puts validador.validar_cep?("123456")            # false
```

## 📑 Capítulo 2: `method_missing` (A Captura Reativa no Runtime)

### O Conceito

No Ruby, quando você chama um método em um objeto, o interpretador percorre a árvore hierárquica de classes procurando por esse método. Se ele chega ao fim da busca (na classe `BasicObject`) e nada é encontrado, o Ruby não desiste de imediato. Ele faz uma segunda varredura procurando por um método chamado `method_missing`.

Ao sobrescrever `method_missing`, você cria uma "rede de segurança" que pode capturar qualquer chamada a métodos inexistentes (métodos fantasmas) e tratá-la em tempo real.

**💻 Exemplo Prático (Ruby Puro): O Tradutor Dinâmico**

Imagine que temos um dicionário de termos em inglês e queremos poder digitar o termo em inglês diretamente como um método para obter a tradução em português.

```ruby
class TradutorDeTermos
  DICIONARIO = {
    apple: "Maçã",
    computer: "Computador",
    house: "Casa"
  }

  def method_missing(nome_metodo, *argumentos, &bloco)
    # Se o nome do método existir no nosso dicionário...
    if DICIONARIO.key?(nome_metodo)
      DICIONARIO[nome_metodo]
    else
      # IMPORTANTE: Sempre repasse o fluxo para super
      # se você não puder tratar a chamada fantasma.
      super
    end
  end

  # OBRIGATÓRIO: Sempre implemente respond_to_missing? ao usar method_missing!
  def respond_to_missing?(nome_metodo, incluir_privado = false)
    DICIONARIO.key?(nome_metodo) || super
  end
end

tradutor = TradutorDeTermos.new
puts tradutor.apple    # Saída: Maçã
puts tradutor.computer # Saída: Computador

# Testando reflexão de métodos
puts tradutor.respond_to?(:apple)  # Saída: true
puts tradutor.respond_to?(:banana) # Saída: false
```

**⚠️ A Regra de Ouro do `method_missing`:**

Nunca reescreva `method_missing` sem reescrever também o `respond_to_missing?`. Se você quebrar essa regra, seu objeto dirá que não sabe responder a um método (`respond_to?` retornará `false`), mas responderá com sucesso se for chamado, quebrando todo o comportamento de reflexão de objetos do Ruby.

### ⚖️ Prós & Contras do `method_missing`

#### 👍🏾 Prós:

- **Extrema Flexibilidade:** Permite lidar com cenários infinitos ou imprevisíveis (ex: ler qualquer nó de um arquivo JSON estruturado que você ainda não conhece).

- **Consumo de Memória Zero no Boot:** Nenhum método é gerado previamente na memória. O sistema é limpo durante a inicialização.

#### 👎🏾 Contras:

- **Penalidade Severa de Performance:** Para cada chamada interceptada, o Ruby precisa subir toda a hierarquia de herança da sua aplicação antes de acionar o `method_missing`. Loops repetitivos usando métodos fantasmas destroem o desempenho da aplicação.

- **Depuração Perigosa:** Se houver um pequeno erro de digitação dentro do seu tratamento de `method_missing`, você pode criar um loop infinito de redirecionamento ou engolir erros de digitação legítimos (ex: chamar `save` em vez de `safe`), dificultando o rastreamento de bugs.

### ✏️ Exercício de Fixação 2

Crie uma classe chamada `AcessoAConfig` que receba um Hash no inicializador. Ela deve permitir ler as chaves do Hash chamando-as como se fossem métodos comuns (ex: `config.host`), mas deve disparar um erro claro caso a chave de configuração consultada não exista. Lembre-se do `respond_to_missing?`.

```ruby
class AcessoAConfig
  def initialize(dados)
    @dados = dados
  end

  def method_missing(nome_metodo, *args, &block)
    if @dados.key?(nome_metodo)
      @dados[nome_metodo]
    else
      puts "⚠️ Configuração '#{nome_metodo}' não configurada."
      super
    end
  end

  def respond_to_missing?(nome_metodo, incluir_privado = false)
    @dados.key?(nome_metodo) || super
  end
end

config = AcessoAConfig.new(host: "localhost", porta: 3000)
puts config.host  # Saída: localhost
# config.usuario  # Vai lançar NoMethodError e exibir o aviso do puts
```

## 📑 Capítulo 3: O Padrão Híbrido (Ghost to Real)
### O Conceito

Este padrão une a eficiência de boot do `method_missing` com a velocidade de execução do `define_method`. Ele funciona como um sistema auto-otimizável:

1. A primeira chamada ao método não existe. O Ruby sobe a árvore e cai no `method_missing`.

2. O `method_missing` intercepta a chamada, realiza o processamento demorado e, antes de devolver o resultado, usa `define_method` para materializar fisicamente o método na memória.

3. Nas próximas chamadas, o método já existe de forma estática no objeto. A performance é instantânea e o Ruby ignora o `method_missing`.

```ruby
class GeradorAutoOtimizado
  def initialize(atributos)
    @atributos = atributos # Ex: { nome: "Thiago" }
  end

  def method_missing(nome_metodo, *args, &block)
    if @atributos.key?(nome_metodo)
      puts "🔮 [Method Missing] Primeira vez de :#{nome_metodo}. Definindo método estático..."
      
      # Define o método na classe do objeto para que ele vire um método real
      self.class.define_method(nome_metodo) do
        @atributos[nome_metodo]
      end

      # Executa o método recém-criado
      send(nome_metodo)
    else
      super
    end
  end

  def respond_to_missing?(nome_metodo, incluir_privado = false)
    @atributos.key?(nome_metodo) || super
  end
end
```

## 🔗 Links de Referência para Aprofundamento

- **Artigo da AppSignal:** [An Introduction to Metaprogramming in Ruby](https://blog.appsignal.com/2023/07/26/an-introduction-to-metaprogramming-in-ruby.html) — Uma introdução prática sobre como manipular métodos e classes em tempo de execução.

- **Documentação Oficial Ruby:** [Module#define_method](https://ruby-doc.org/core-3.0.0/Module.html#method-i-define_method) — Detalhes técnicos sobre assinaturas e comportamentos de bloco de geração de métodos.

- **Guia Prático da Snyk: Ruby Metaprogramming: Is eval() evil?** — Um estudo focado em segurança de código alertando sobre os riscos de injeção de código ao usar metaprogramação com execução de strings.

- Livro Recomendado: "Metaprogramming Ruby 2" de Paolo Perrotta — Considerado a bíblia da metaprogramação em Ruby, ensina todos os feitiços e feitiçarias da linguagem de forma extremamente didática e técnica.

## 🏆 Desafio Final: O Mapeador de Schema Dinâmico

Para consolidar todos os aprendizados do seu PDI de Metaprogramação, você deve resolver o seguinte problema de engenharia:

Contexto: Você está criando um leitor de payload JSON genérico para integração de sistemas. O seu mapeador deve receber um Hash complexo de registros.

### Requisitos:

1. A classe principal deve se chamar `MapeadorDeDados`.

2. Ela deve responder de forma "preguiçosa" aos nomes das chaves de dados do Hash (usando `method_missing`).

3. No entanto, para garantir o desempenho máximo do sistema em loops de exportação, o método deve ser materializado em definitivo (`define_method`) na primeira vez em que for acessado.

4. O `respond_to?` do seu objeto deve retornar true para chaves válidas que ainda não foram materializadas fisicamente na memória.