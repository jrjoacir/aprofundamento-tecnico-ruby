module CasoUso
  module Cliente
    class Listar
      def executar
        Repositorio::Cliente.listar
      end
    end
  end
end