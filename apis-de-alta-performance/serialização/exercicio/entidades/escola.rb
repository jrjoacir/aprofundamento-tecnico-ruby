module Entidades
  class Escola
    attr_accessor :id, :nome, :alunos, :aluno_ids

    def initialize(nome:, alunos: )
      @id = rand(999)
      @nome = nome
      @alunos = alunos
      @aluno_ids = alunos.map(&:id)
    end
  end
end
