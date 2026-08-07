require 'alba'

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

puts "Primeiro aluno:"
aluno = alunos.first
puts AlbaSerializadores::Aluno.new(aluno).serialize
puts

puts 'Escola:'
escola = Entidades::Escola.new(nome: 'A escola', alunos: alunos)
puts AlbaSerializadores::Escola.new(escola).serialize
