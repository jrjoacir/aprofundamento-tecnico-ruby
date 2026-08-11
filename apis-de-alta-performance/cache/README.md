# LIVRO: ENGENHARIA DE APIS RESILIENTES E DE ALTA PERFORMANCE EM RUBY ON RAILS

## CAPÍTULO 2: CACHING ESTRATÉGICO — HTTP CACHING, ETAGS E REDIS

### 2.1 O que é Caching Estratégico e a Camada HTTP (Nível: Básico)

A forma mais eficiente de acelerar uma API não é otimizar o código de processamento, mas sim **evitar executar o código de processamento**. Caching estratégico é a prática de armazenar os resultados de operações dispendiosas (consultas SQL, chamadas de rede ou renderizações de dados) para reutilização em requisições subsequentes.

Arquiteturas de API em grande escala dividem o cache em duas dimensões principais:

1. **Cache no Nível de Transporte (HTTP Caching):** Instruções enviadas através de cabeçalhos HTTP para que o próprio cliente (browser, aplicativo móvel) ou proxies intermediários (CDNs como Cloudflare, Fastly, CloudFront) armazenem e sirvam a resposta sem sequer tocar no seu servidor Rails.
2. **Cache no Nível de Aplicação (App Caching):** Armazenamento em memória rápida (como o Redis) dentro da sua infraestrutura para evitar reprocessar consultas no banco de dados ou chamadas a microsserviços.

#### O Cabeçalho `Cache-Control`

O mecanismo fundamental do HTTP Caching é o cabeçalho `Cache-Control`. Ele dita quem pode armazenar a resposta e por quanto tempo ela é considerada "fresca" (*fresh*).

Diretivas essenciais:

- `public`: A resposta pode ser armazenada por qualquer intermediário (CDNs, proxies reverse, browsers).
- `private`: A resposta contém dados de um usuário específico e só pode ser armazenada pelo cliente final (navegador/app), jamais por CDNs públicas.
- `no-cache`: O cache pode armazenar a resposta, mas **deve revalidar** com o servidor de origem antes de servi-la ao cliente.
- `no-store`: Proíbe estritamente o armazenamento da resposta em qualquer camada de cache.
- `max-age=<segundos>`: Define o tempo de vida (TTL - Time To Live) do recurso em segundos.

#### Exemplo Prático no Rails

```ruby
# app/controllers/api/v1/plans_controller.rb
module Api
  module V1
    class PlansController < ApplicationController
      def index
        # Tabela de planos e preços muda raramente. Podemos usar cache público.
        plans = Plan.all

        # Define Cache-Control: public, max-age=86400 (24 horas)
        expires_in 24.hours, public: true

        render json: PlanSerializer.new(plans).to_json
      end

      def profile
        # Dados do perfil são privados do usuário logado
        user = current_user

        # Define Cache-Control: private, max-age=300 (5 minutos)
        expires_in 5.minutes, public: false

        render json: UserSerializer.new(user).to_json
      end
    end
  end
end
```

### 2.2 Validação Condicional: ETags e Last-Modified (Nível: Intermediário)

Quando o tempo de expiração (`max-age`) vence, ou quando a API utiliza `no-cache`, o cliente precisa verificar se a informação mudou. Em vez de transferir todo o payload novamente, a API pode utilizar **Requisições Condicionais**.

Se o recurso não sofreu alterações desde a última consulta, o servidor responde com o código HTTP `304 Not Modified` com o **corpo da resposta totalmente vazio**. Isso reduz drasticamente o consumo de banda de rede e a latência de transferência.

#### Funcionamento dos Mecanismos de Validação


|                                      |                                               |                                                               |
| ------------------------------------ | --------------------------------------------- | ------------------------------------------------------------- |
| **Cabeçalho do Servidor (Resposta)** | **Cabeçalho do Cliente (Próxima Requisição)** | **Mecanismo**                                                 |
| `ETag`                               | `If-None-Match`                               | Validação baseada em Hash do conteúdo ou timestamp do estado. |
| `Last-Modified`                      | `If-Modified-Since`                           | Validação baseada na data/hora de modificação do registro.    |


#### O Padrão `stale?` e `fresh_when` no Rails

O Rails abstrai o cálculo e validação de ETags através dos métodos `fresh_when` e `stale?`. O próprio framework gera um Hash MD5 combinando a chave do modelo, a coluna `updated_at` e a versão da view/serializer.

```ruby
# app/controllers/api/v1/products_controller.rb
module Api
  module V1
    class ProductsController < ApplicationController
      def show
        product = Product.find(params[:id])

        # O método stale? faz duas coisas:
        # 1. Injeta o cabeçalho ETag e Last-Modified na resposta.
        # 2. Compara com os cabeçalhos 'If-None-Match' ou 'If-Modified-Since' da requisição.
        # 3. Se não houver alteração, renderiza automaticamente status HTTP 304 sem corpo.
        return unless stale?(product)

        # Este código pesado de serialização SÓ roda se o registro mudou no banco!
        render json: ProductSerializer.new(product).to_json
      end
    end
  end
end
```

#### Fluxo de Comunicação HTTP com ETag

```plaintext
[ Cliente / App ]                                  [ API Rails ]
       |                                                 |
       |--- GET /api/v1/products/42 -------------------->| (Busca no Postgres)
       |<-- HTTP 200 OK (ETag: "w/12345", Body: {...}) ---|
       |                                                 |
       | (Tempo passa, cliente faz nova requisição)      |
       |                                                 |
       |--- GET /api/v1/products/42 -------------------->|
       |    Header: If-None-Match: "w/12345"             | (Rails calcula ETag do ID 42)
       |                                                 | (Compara: "w/12345" == "w/12345")
       |<-- HTTP 304 Not Modified (Sem Body/Payload) ----|
```

### 2.3 Cache de Fragmentos e Baixa Camada com Redis (Nível: Avançado)

O HTTP Caching resolve o tráfego da rede externa, mas se a requisição chegar ao Rails (cache miss no CDN), a aplicação precisa responder o mais rápido possível. É aqui que entra o **Redis** como camada de cache de chave-valor em memória.

Em vez de armazenar a resposta HTTP inteira, podemos armazenar **fragmentos de dados** calculados ou agrupados.

#### Configurando o Redis como Cache Store

No Rails, configuramos o Redis através da gem `redis` e da estratégia `:redis_cache_store`.

```ruby
# config/environments/production.rb
config.cache_store = :redis_cache_store, {
  url: ENV.fetch("REDIS_CACHE_URL", "redis://localhost:6379/1"),
  connect_timeout:    30,  # segundos
  read_timeout:       0.2, # 200ms - falha rápido se o Redis estiver sobrecarregado
  write_timeout:      0.5,
  pool_size:          ENV.fetch("RAILS_MAX_THREADS", 5).to_i,
  reconnect_attempts: 1
}
```

#### Estratégias de Low-Level Caching com `Rails.cache.fetch`

O padrão fundamental para interação com o Redis é o `Rails.cache.fetch`. Ele busca a chave no Redis:

- Se existir (**Cache Hit**), descompila e retorna o valor imediatamente.
- Se não existir (**Cache Miss**), executa o bloco de código, armazena o resultado no Redis com o tempo de expiração estipulado e o retorna.

```ruby
# app/services/analytics/dashboard_stats_service.rb
module Analytics
  class DashboardStatsService
    def self.call(account)
      # Padrão de chave dinâmica com versão automática via updated_at
      cache_key = "accounts/#{account.id}/dashboard_stats-v1-#{account.updated_at.to_i}"

      Rails.cache.fetch(cache_key, expires_in: 1.hour) do
        # Operação custosa no banco de dados (agregações, SUM, COUNT)
        {
          total_revenue: account.orders.completed.sum(:amount_cents),
          active_customers: account.customers.where(active: true).count,
          calculated_at: Time.current.iso8601
        }
      end
    end
  end
end
```

#### Invalidação Automática por Cascatas de `touch`

Uma das melhores práticas no Rails é evitar deletar chaves do Redis manualmente. Em vez disso, altere a versão da chave inserindo o timestamp de modificação (`updated_at`).

Ao utilizar a opção `touch: true` nos relacionamentos do ActiveRecord, salvar um registro filho atualiza automaticamente o `updated_at` do registro pai, **invalidando a chave de cache implicitamente**:

```ruby
# app/models/order.rb
class Order < ApplicationRecord
  # Sempre que um pedido é atualizado ou criado, atualiza o updated_at do Account
  belongs_to :account, touch: true 
end
```

### 2.4 Proteção da Infraestrutura: Cache Invalidation, Stampede e Thundering Herd (Nível: Expert)

Em ambientes com alto volume de acessos por segundo, o mecanismo de cache pode se tornar a razão da queda do seu banco de dados se não for devidamente protegido contra efeitos colaterais de concorrência.

#### O Problema do Cache Stampede (ou Thundering Herd)

Imagine uma chave de cache no Redis que armazena os dados da página principal da sua API, acessada **2.000 vezes por segundo**.

No momento exato em que o TTL (tempo de expiração) dessa chave vence:

1. O Redis apaga a chave.
2. Centenas de requisições simultâneas consultam o Redis e recebem um **Cache Miss**.
3. **Todas essas centenas de threads iniciam a consulta pesada no PostgreSQL ao mesmo tempo** para tentar recriar o cache.
4. O banco de dados sofre um pico extremo de uso de CPU, esgota o pool de conexões e a aplicação sai do ar.

```plaintext
[ Cache Expira ] 
      |
      +---> Requisição 1  --- (Cache Miss) ---> [ Consulta SQL Pesada ] --+
      +---> Requisição 2  --- (Cache Miss) ---> [ Consulta SQL Pesada ] --|---> BANCO DE DADOS
      +---> Requisição N  --- (Cache Miss) ---> [ Consulta SQL Pesada ] --+     SOBRECARREGADO!
```

#### Solução 1: `race_condition_ttl` (Proteção Nativa do Rails)

O Rails possui uma solução nativa contra o *Cache Stampede*. Ao passar o parâmetro `race_condition_ttl`, quando a chave expira, o primeiro processo que detectar a expiração **estende o tempo de vida da chave antiga no Redis por alguns segundos** enquanto recomputa o novo valor em background.

Todas as outras requisições concorrentes continuam recebendo o dado "desatualizado" do Redis temporariamente, sem tocar no banco de dados.

```ruby
# Uso do race_condition_ttl
Rails.cache.fetch("global_trending_topics", expires_in: 30.minutes, race_condition_ttl: 15.seconds) do
  # Apenas UMA thread/processo executará esta consulta pesada no banco.
  # Todas as outras threads receberão o valor antigo durante os 15s de tolerância.
  Topic.calculate_trending_metrics
end
```

#### Solução 2: Padrão Early Background Refresh (Recalculamento Assíncrono)

Para dados críticos que nunca podem sofrer latência no request do usuário, desvincule a geração do cache da requisição HTTP.

Utilize um Worker assíncrono (Sidekiq, Solid Queue) rodando em background (via cron job ou eventos) para atualizar a chave no Redis periodicamente.

```ruby
# app/sidekiq/refresh_system_metrics_job.rb
class RefreshSystemMetricsJob
  include Sidekiq::Job

  def perform
    metrics = SystemMetric.generate_heavy_report
    
    # Gravamos no Redis sem expiração curta (gerido inteiramente pelo Worker)
    Rails.cache.write("system_metrics_report", metrics)
  end
end

# No Controller da API:
class Api::V1::MetricsController < ApplicationController
  def index
    # O controller APENAS lê o Redis. A resposta é instantânea (O(1)).
    metrics = Rails.cache.read("system_metrics_report") || {}
    render json: metrics
  end
end
```

### 2.5 Glossário Técnico

- **ETag (Entity Tag):** Um identificador único (geralmente um Hash MD5) atribuído por um servidor web a uma versão específica de um recurso. É utilizado para validação de cache HTTP e requisições condicionais.
- **Cache Stampede (Thundering Herd):** Anomalia de sistemas concorrentes que ocorre quando um item de cache muito acessado expira, fazendo com que múltiplas requisições paralelas tentem recomputar o mesmo dado simultaneamente no banco de dados, podendo derrubar a infraestrutura.
- **Cache Invalidation (Invalidação de Cache):** O processo de declarar um dado armazenado no cache como obsoleto para que ele seja removido ou atualizado. Considerado um dos problemas mais difíceis da Ciência da Computação devido aos riscos de inconsistência.
- **Conditional Request (Requisição Condicional):** Requisição HTTP que inclui cabeçalhos como `If-None-Match` ou `If-Modified-Since`. Se a condição for verdadeira (o dado não mudou), o servidor responde com código `304 Not Modified` sem enviar o corpo da resposta.
- **TTL (Time To Live):** O tempo de vida útil pré-determinado de um registro no cache. Após a expiração do TTL, o dado é considerado expirado e deve ser removido ou recomputado.
- **Race Condition TTL:** Parâmetro no Rails que permite estender temporariamente o tempo de vida de uma chave expirada para evitar que múltiplos processos tentem regravá-la ao mesmo tempo.

### 📚 Referências e Leitura Recomendada

- **Rails Guides: Caching with Rails:** Guia oficial cobrindo HTTP Caching, `stale?`, `fresh_when` e estratégias de `Rails.cache` [https://guides.rubyonrails.org/caching_with_rails.html](https://guides.rubyonrails.org/caching_with_rails.html)
- **MDN Web Docs: HTTP Caching:** Documentação completa sobre as diretivas de `Cache-Control`, `ETag` e requisições condicionais [https://developer.mozilla.org/en-US/docs/Web/HTTP/Caching](https://developer.mozilla.org/en-US/docs/Web/HTTP/Caching)
- **Redis Caching Strategy & Patterns:** Documentação e melhores práticas sobre a utilização do Redis como chave-valor em memória [https://redis.io/docs/latest/develop/use/patterns/](https://redis.io/docs/latest/develop/use/patterns/)
- **Heroku Architecture Dev Center: HTTP Caching in Rails:** Exemplos práticos sobre arquitetura de cache com proxies reversos e CDNs [https://devcenter.heroku.com/articles/caching-strategies-rails-nginx](https://devcenter.heroku.com/articles/caching-strategies-rails-nginx)
