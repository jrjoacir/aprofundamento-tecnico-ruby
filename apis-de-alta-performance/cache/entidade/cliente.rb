module Entidade
  class Cliente
    attr_reader :id, :nome, :documento

    def initialize(id: rand(999), nome:, documento:)
      @id = id
      @nome = nome
      @documento = documento
    end

    def to_h
      {
        id: id,
        nome: nome,
        documento: documento
      }
    end
  end
end
