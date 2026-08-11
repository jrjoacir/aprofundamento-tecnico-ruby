module CasoUso
  module Cliente
    class Atualizar
      def initialize(id, atributos)
        @id = id
        @atributos = atributos
      end

      def executar
        cliente = Entidade::Cliente.new(id: @id, nome: @atributos[:nome], documento: @atributos[:documento])
        Repositorio::Cliente.atualizar(cliente)
      end
    end
  end
end