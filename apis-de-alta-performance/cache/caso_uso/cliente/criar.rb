module CasoUso
  module Cliente
    class Criar
      def initialize(atributos)
        @atributos = atributos
      end

      def executar
        cliente = Entidade::Cliente.new(nome: @atributos[:nome], documento: @atributos[:documento])
        Repositorio::Cliente.criar(cliente)
      end
    end
  end
end