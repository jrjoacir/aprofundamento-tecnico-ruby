module Controlador
  module Cliente
    PREFIXO_CHAVE_CACHE = 'cliente_'

    class << self
      def exibir(id)
        Cache.ler(PREFIXO_CHAVE_CACHE + id.to_s, tempo_expiracao_segundos: 3000) do
          CasoUso::Cliente::Recuperar.new(id).executar.to_h
        end
      end

      def atualizar(id, params)
        Cache.escrever(PREFIXO_CHAVE_CACHE + id.to_s, 3000) { CasoUso::Cliente::Atualizar.new(id, params).executar.to_h }
      end

      def criar(params)
        cliente_criado = CasoUso::Cliente::Criar.new(params).executar.to_h
        Cache.escrever(PREFIXO_CHAVE_CACHE + cliente_criado[:id].to_s, 3000) { cliente_criado }
      end

      def remover(id)
        CasoUso::Cliente::Remover.new(id).executar
        Cache.expirar(PREFIXO_CHAVE_CACHE + id.to_s)
      end

      def listar
        CasoUso::Cliente::Listar.new.executar.map(&:to_h)
      end
    end
  end
end
