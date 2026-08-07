module JsonApiSerializadores
  class Escola
    include JSONAPI::Serializer

    attributes :id, :nome
    set_type :escola

    has_many :alunos, serializer: JsonApiSerializadores::Aluno
  end
end
