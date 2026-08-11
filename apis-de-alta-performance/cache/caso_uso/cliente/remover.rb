module CasoUso
  module Cliente
    class Remover
      def initialize(id)
        @id = id
      end

      def executar
        Repositorio::Cliente.remover(@id)
      end
    end
  end
end