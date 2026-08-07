module AlbaSerializadores
  class Escola
    include Alba::Resource

    attributes :id, :nome

    many :alunos, resource: AlbaSerializadores::Aluno
  end
end
