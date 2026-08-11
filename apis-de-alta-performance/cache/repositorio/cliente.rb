module Repositorio
  class Cliente
    class << self
      def criar(cliente)
        BaseDados::Cliente.clientes.merge!(cliente.id => {
          id: cliente.id,
          nome: cliente.nome,
          documento: cliente.documento,
          criado_em: Time.now
        })
        buscar(cliente.id)
      end

      def buscar(id)
        cliente = BaseDados::Cliente.clientes[id]
        Entidade::Cliente.new(id: cliente[:id], nome: cliente[:nome], documento: cliente[:documento])
      end

      def atualizar(cliente)
        cliente_recuperado = buscar(cliente.id)
        cliente_atualizado = BaseDados::Cliente.clientes[cliente.id].merge!(
          {
            nome: cliente.nome || cliente_recuperado.nome,
            documento: cliente.documento || cliente_recuperado.documento,
            atualizado_em: Time.now
          }
        )
        Entidade::Cliente.new(id: cliente_atualizado[:id], nome: cliente_atualizado[:nome], documento: cliente_atualizado[:documento])
      end

      def listar
        BaseDados::Cliente.clientes.map do |id, cliente|
          Entidade::Cliente.new(id: cliente[:id], nome: cliente[:nome], documento: cliente[:documento])
        end
      end

      def remover(id)
        cliente = buscar(id)
        BaseDados::Cliente.clientes.delete(cliente.id)
      end
    end
  end
end
