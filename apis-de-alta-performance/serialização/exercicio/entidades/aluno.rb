module Entidades
  class Aluno
    attr_accessor :id, :nome

    def initialize(nome:)
      @id = rand(999)
      @nome = nome
    end
  end
end
