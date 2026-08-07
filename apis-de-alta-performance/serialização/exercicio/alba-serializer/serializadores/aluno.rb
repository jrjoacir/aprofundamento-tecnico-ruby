module AlbaSerializadores
  class Aluno
    include Alba::Resource

    attributes :id, :nome
  end
end
