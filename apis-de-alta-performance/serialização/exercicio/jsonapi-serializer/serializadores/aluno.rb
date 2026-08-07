module JsonApiSerializadores
  class Aluno
    include JSONAPI::Serializer

    attributes :id, :nome
    set_type :aluno
  end
end
