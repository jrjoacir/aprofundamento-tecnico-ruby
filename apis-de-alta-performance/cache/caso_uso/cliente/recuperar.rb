module CasoUso
  module Cliente
    class Recuperar
      def initialize(id)
        @id = id
      end

      def executar
        Repositorio::Cliente.buscar(@id)
      end
    end
  end
end