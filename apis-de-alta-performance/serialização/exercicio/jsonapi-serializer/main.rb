# gem install jsonapi-serializer
require 'bundler/inline'

# Instala a gem em ambiente de script puro se necessário
gemfile do
  source 'https://rubygems.org'
  gem 'jsonapi-serializer'
end

require 'jsonapi/serializer'

# Se você não quiser adicionar uma gem nova (como o ActiveSupport), pode resolver o problema criando o método .present? manualmente
# no seu script puro usando Monkey Patching.O erro acontece porque a biblioteca espera que qualquer objeto responda a .present?.
# Em Ruby puro, basta definir esse método nas classes Object e NilClass antes de carregar o serializer:

# Defina o comportamento do método para Ruby puro

# Adiciona métodos necessários para o funcionamento do jsonapi-serializer às classes Object e NilClass
class Object
  def blank?
    respond_to?(:empty?) ? !!empty? : !self
  end

  def present?
    !blank?
  end

  def presence
    present? ? self : nil
  end
end

class NilClass
  def blank?
    true
  end

  def present?
    false
  end

  def presence
    nil
  end
end

require_relative '../entidades/aluno'
require_relative '../entidades/escola'
require_relative 'serializadores/aluno'
require_relative 'serializadores/escola'

NOMES = [
  'Maria Silva',
  'José Santos',
  'Ana Oliveira',
  'João Souza',
  'Francisca Pereira',
  'Antônio Ferreira',
  'Júlia LimaPedro Alves',
  'Lucas Rodrigues',
  'Mariana Costa'
]

alunos = NOMES.map do |nome|
  Entidades::Aluno.new(nome: nome)
end
escola = Entidades::Escola.new(nome: 'A escola', alunos: alunos)

puts "Primeiro aluno:"
puts JsonApiSerializadores::Aluno.new(alunos.first).serializable_hash
puts
puts "Escola:"
puts JsonApiSerializadores::Escola.new(escola, include: [:alunos]).serializable_hash
