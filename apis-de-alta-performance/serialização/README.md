# LIVRO: ENGENHARIA DE APIS RESILIENTES E DE ALTA PERFORMANCE EM RUBY ON RAILS

## CAPÍTULO 1: SERIALIZAÇÃO — ARQUITETURA DE CONTRATOS, GC PRESSURE E ALTA PERFORMANCE

### 1.1 O que é Serialização e por que ela Importa? (Nível: Básico)

Serializar é o processo de converter objetos na memória da aplicação (como estruturas do ActiveRecord, POROs ou Hashes) em um formato de dados portátil e interoperável — quase sempre **JSON** em APIs REST modernas.

No ecossistema Ruby on Rails, a facilidade de desenvolvimento muitas vezes mascara a responsabilidade desse processo. O banco de dados representa o **modelo de persistência**, enquanto o payload JSON representa o **contrato de comunicação pública**. Misturar esses dois conceitos é um dos erros arquiteturais mais comuns em sistemas que precisam escalar.

#### A Armadilha do `render json: @user`

Quando iniciamos no Rails, é tentador expor registros diretamente:

```ruby
# app/controllers/api/v1/users_controller.rb
class Api::V1::UsersController < ApplicationController
  def show
    user = User.find(params[:id])
    
    # O Rails chama user.as_json sob o capô
    render json: user 
  end
end
```

**Por que isso é um problema de arquitetura?**

1. **Vazamento de Abstração:** O esquema do seu banco de dados fica acoplado à sua API. Se você renomear uma coluna no Postgres (ex: `crypted_password` ou `internal_status`), o contrato público da API quebra.
2. **Segurança:** Atributos sensíveis (`tokens`, `hashed_password`, `pii_data`) podem ser expostos acidentalmente se novos campos forem adicionados à tabela.
3. **Falta de Padronização:** Dificulta a evolução de versionamento e customização de tipos (como formatar datas em ISO8601 de forma consistente).



#### Construindo Contratos Isolados com Ruby Puro

Para separar a persistência do contrato sem depender de gems externas, você pode usar **Ruby puro (PORO - Plain Old Ruby Object)** combinado com a Standard Library `json` ou com a gem ultra-rápida `oj` (Optimized JSON):

```ruby
# Serializer em Ruby Puro (PORO)
module Api
  module V1
    class UserSerializer
      def initialize(user)
        @user = user
      end

      # Converte o objeto em um Hash estruturado segundo o contrato
      def as_json(_options = {})
        {
          id: @user.id,
          name: @user.name,
          email: @user.email,
          created_at: @user.created_at.iso8601
        }
      end

      # Serialização direta para String JSON
      def to_json(_options = {})
        JSON.generate(as_json)
      end
    end
  end
end

# Uso com a gem Oj em Ruby puro para ganho de performance manual:
require 'oj'
user = User.first
hash_data = Api::V1::UserSerializer.new(user).as_json
json_string = Oj.dump(hash_data, mode: :compat) # Converte o Hash em String de forma otimizada
```

Ao isolar o contrato, garantimos que mudanças no modelo interno não afetem a resposta consumida pelos clientes da API.

### 1.2 O Gargalo Invisível: Garbage Collector e ActiveModel::Serializers (Nível: Intermediário)

Em APIs com tráfego modesto ou payloads pequenos, quase qualquer biblioteca de serialização funciona. No entanto, em aplicações de alto throughput, a serialização costuma ser o principal gargalo de CPU e memória da aplicação — superando até mesmo o tempo gasto no processamento de rotas e banco de dados.

#### Entendendo a `GC Pressure` (Pressão no Garbage Collector)

A gem historicamente popular `active_model_serializers` (AMS) e métodos padrão como `as_json` constroem mapas intermediários de objetos.

Quando você busca 1.000 registros no banco e passa por um serializer tradicional, o seguinte fluxo acontece na memória RAM:

1. O Rails instancia **1.000 objetos ActiveRecord**.
2. O AMS instancia **1.000 objetos Serializer**.
3. Cada serializer constrói um **Hash intermediário** no Ruby.
4. Tipos como datas e numéricos são convertidos em **novas Strings em memória**.
5. O parser JSON lê esse gigante grafo de Hashes e cria a **String JSON final**.
6. Milhares de Hashes e Strings intermediários viram "lixo" no Heap do Ruby, **forçando o Garbage Collector (GC) a pausar a execução da aplicação para limpar a memória.**



#### O Problema do "N+1 de Object Allocation" com ActiveModel::Serializers

```ruby
# Exemplo usando ActiveModel::Serializers (AMS)
class ItemSerializer < ActiveModel::Serializer
  attributes :id, :name, :price
end

class OrderSerializer < ActiveModel::Serializer
  attributes :id, :total_amount
  has_many :items, serializer: ItemSerializer
end
```

Se a requisição buscar 500 pedidos, cada um contendo 10 itens:

- Serão instanciados **500 OrderSerializers** e **5.000 ItemSerializers**.
- Serão gerados **dezenas de milhares de Hashes temporários**.
- A requisição perde centenas de milissegundos apenas alocando e desalocando memória.



### 1.3 Serializadores de Alta Performance em Ação (Nível: Avançado)

Para resolver o gargalo do Garbage Collector, surgiram bibliotecas projetadas sob os paradigmas de **Zero/Low Allocation**, descritores compilados e suporte a **extensões C**.

Abaixo vemos como implementar a mesma estrutura usando as principais gems do mercado.

#### 1. Panko Serializer (Extensões em C com Oj)

O **Panko** utiliza `Oj::StringWriter` via C, escrevendo a string JSON diretamente na memória buffer sem instanciar Hashes intermediários no Ruby.

```ruby
# Gemfile: gem 'panko_serializer'

class UserSerializer < Panko::Serializer
  attributes :id, :name, :email
end

class EventSerializer < Panko::Serializer
  attributes :id, :name, :payload, :created_at
  has_one :user, serializer: UserSerializer

  def created_at
    object.created_at.iso8601
  end
end

# No Controller:
events = Event.includes(:user).limit(1000)
rendered_json = Panko::ArraySerializer.new(
  events,
  each_serializer: EventSerializer
).to_json

render json: rendered_json, status: :ok
```



#### 2. JSONAPI::Serializer (Antigo Fast JSON API)

Criado focado na especificação **JSON:API**, gera respostas padronizadas e otimizadas sem instanciar múltiplos objetos internos por associação.

```ruby
# Gemfile: gem 'jsonapi-serializer'

class UserSerializer
  include JSONAPI::Serializer
  attributes :name, :email
end

class EventSerializer
  include JSONAPI::Serializer
  attributes :name, :payload, :created_at
  
  belongs_to :user, serializer: UserSerializer
end

# No Controller:
events = Event.includes(:user).limit(1000)
# Retorna a estrutura JSON:API serializada com suporte nativo a sideloading
rendered_hash = EventSerializer.new(events, include: [:user]).serializable_hash
render json: rendered_hash.to_json, status: :ok
```



#### 3. Alba (Ruby Puro Altamente Otimizado)

Projetado para ser agnóstico, leve e rápido sem exigir extensões nativas compiladas em C.

```ruby
# Gemfile: gem 'alba'

class UserResource
  include Alba::Resource
  attributes :id, :name, :email
end

class EventResource
  include Alba::Resource
  attributes :id, :name, :payload

  one :user, resource: UserResource
  
  attribute :created_at do |event|
    event.created_at.iso8601
  end
end

# No Controller:
events = Event.includes(:user).limit(1000)
rendered_json = EventResource.new(events).serialize

render json: rendered_json, status: :ok
```


|                         |                                    |                                   |                                       |                                          |
| ----------------------- | ---------------------------------- | --------------------------------- | ------------------------------------- | ---------------------------------------- |
| **Característica**      | **ActiveModel::Serializers (AMS)** | **JSONAPI::Serializer**           | **Alba**                              | **Panko Serializer**                     |
| **Abordagem Interna**   | Instanciação em Ruby / Hashes      | Ruby / Estrutura JSON:API         | Ruby puro altamente otimizado         | Extensões C (`Oj::StringWriter`)         |
| **Alocação de Objetos** | Alta (Dispara muito o GC)          | Baixa                             | Baixa                                 | Mínima (Quase Zero)                      |
| **Padrão Padrão**       | Livre / Hash                       | JSON:API estrito                  | Flexível                              | Flexível                                 |
| **Uso Recomendado**     | Projetos legados                   | APIs que adotam o padrão JSON:API | APIs de alta performance em Ruby puro | Endpoints de altíssimo volume/throughput |


### 1.4 Otimização Extrema: Serialização Nativa no Banco de Dados (Nível: Expert)

Quando um endpoint precisa responder payloads gigantescos (ex: relatórios, exportações de dados ou feeds de sincronização) e a latência precisa ser menor que 20ms, **a melhor serialização em Ruby é aquela que não acontece no Ruby**.

Bancos relacionais como o **PostgreSQL** possuem funções nativas de JSON altamente otimizadas em C. Podemos delegar a montagem do JSON inteiramente para o Postgres e passar a string resultante diretamente para a resposta HTTP.

#### O Padrão SQL Direct-to-JSON

```ruby
# app/services/reports/high_performance_user_exporter.rb
module Reports
  class HighPerformanceUserExporter
    def self.call_as_json(company_id)
      sql = <<~SQL.squish
        SELECT COALESCE(json_agg(
          json_build_object(
            'id', u.id,
            'email', u.email,
            'name', u.name,
            'created_at', to_char(u.created_at, 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
          )
        ), '[]')
        FROM users u
        WHERE u.company_id = $1
      SQL

      sanitized_sql = ActiveRecord::Base.sanitize_sql_array([sql, company_id])
      ActiveRecord::Base.connection.select_value(sanitized_sql)
    end
  end
end

# No Controller:
class Api::V1::ExportsController < ApplicationController
  def index
    raw_json = Reports::HighPerformanceUserExporter.call_as_json(current_company.id)

    # O Rails não aloca NENHUM objeto de modelo ou serializer!
    # Devolve diretamente a string retornada do Postgres.
    render json: raw_json, status: :ok
  end
end
```

### 1.5 Arquitetura e Design de Contratos de API em Escala

Performance de serialização não depende apenas da gem escolhida, mas de como o **contrato** da API foi projetado.

- **Sparse Fieldsets (Campos Selecionáveis):** Permita que o cliente informe quais campos deseja receber (`GET /api/v1/contacts?fields=id,email`). Isso reduz a conversão de dados na memória.
- **Evitar Profundidade Excessiva de Relacionamentos:** Em vez de retornar uma árvore profunda de objetos aninhados (ex: `User -> Orders -> LineItems -> Product`), prefira expor endpoints específicos ou utilizar documentos achatados.

### 1.6 Glossário Técnico

- **Serialização (Serialization):** É o processo de traduzir estruturas de dados complexas ou objetos presentes na memória RAM da aplicação (como uma instância de classe no Ruby) em um formato de texto ou binário que possa ser transmitido através de uma rede (como o protocolo HTTP usando formato JSON) ou armazenado em disco.
- **Benchmarks:** Testes comparativos padronizados e mensuráveis aplicados a códigos ou bibliotecas sob as mesmas condições. Servem para quantificar métricas de desempenho, tais como: tempo de resposta (latência), número de operações por segundo, uso de CPU e total de alocação de memória.
- **Stream (ou Streaming):** Refere-se a um fluxo contínuo e sequencial de dados processados em partes (*chunks*). Em vez de carregar todo o payload na memória RAM para só então enviá-lo, a aplicação vai gravando e transmitindo os dados gradualmente na conexão de rede à medida que os processa.

### 📚 Referências e Leitura Recomendada

- **Panko Serializer (Documentação Oficial):** Entenda a arquitetura baseada em descritores e `Oj::StringWriter` [https://panko.dev/](https://panko.dev/)
- **JSONAPI::Serializer (Repositório GitHub):** Implementação de alto desempenho da especificação JSON:API em Ruby [https://github.com/jsonapi-serializer/jsonapi-serializer](https://github.com/jsonapi-serializer/jsonapi-serializer)
- **Alba Gem (Repositório GitHub):** Exemplos e benchmarks comparativos entre os principais serializadores da comunidade [https://github.com/okuramasafumi/alba](https://github.com/okuramasafumi/alba)
- **Oj Gem (Optimized JSON for Ruby):** Leitura sobre os modos de operação do parser JSON em C [https://github.com/ohler55/oj](https://github.com/ohler55/oj)
- **PostgreSQL JSON Functions:** Guia de como utilizar `json_build_object` e `json_agg` para alta performance [https://www.postgresql.org/docs/current/functions-json.html](https://www.postgresql.org/docs/current/functions-json.html)
