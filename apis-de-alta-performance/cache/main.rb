require_relative 'cache'
require_relative 'base_dados/cliente'
require_relative 'entidade/cliente'
require_relative 'repositorio/cliente'
require_relative 'caso_uso/cliente/criar'
require_relative 'caso_uso/cliente/atualizar'
require_relative 'caso_uso/cliente/recuperar'
require_relative 'caso_uso/cliente/remover'
require_relative 'caso_uso/cliente/listar'
require_relative 'controlador/cliente'

puts
puts ':::::::::Teste de Cache::::::::::'
puts 
puts 'Cache atual:'
puts  Cache.listar

chave = 'chave-1'
puts
puts 'Lendo/escrevendo cache:'
puts Cache.ler(chave, tempo_expiracao_segundos: 600) { 'Olá cache' }
puts

puts
puts 'Cache atual:'
puts  Cache.listar
puts

puts
puts 'Expirar cache:'
puts Cache.expirar(chave)

puts
puts 'Cache atual:'
puts  Cache.listar

puts
puts 'Excluir caches expirados:'
puts Cache.excluir_expirados

puts
puts 'Cache atual:'
puts  Cache.listar

puts
puts ':::::::::Teste de Cache com controlador de Cliente::::::::::'
puts
puts 'Criar cliente:'
puts cliente_criado = Controlador::Cliente.criar(nome: 'Primeiro cliente', documento: '123')
puts 'cliente criado!'

puts
puts 'Cache:'
puts Cache.listar
puts

puts 'Atualizar cliente'
puts cliente_atualizado = Controlador::Cliente.atualizar(cliente_criado[:id], {nome: 'Cliente novo nome'})
puts 'cliente atualizado!'

puts
puts 'Cache:'
puts Cache.listar
puts

puts 'Exibir cliente:'
puts cliente_recuperado = Controlador::Cliente.exibir(cliente_atualizado[:id])
puts 'cliente recuperado!'

puts
puts 'Cache:'
puts Cache.listar
puts

puts 'Criar mais 2 clientes'
Controlador::Cliente.criar(nome: 'Segundo cliente', documento: '456')
Controlador::Cliente.criar(nome: 'Terceiro cliente', documento: '789')
puts 'clientes criados!'
puts

puts 'Listar clientes:'
puts Controlador::Cliente.listar
puts 'clientes listados!'

puts
puts 'Cache:'
puts Cache.listar
puts

puts 'Excluir cliente:'
puts Controlador::Cliente.remover(cliente_recuperado[:id])
puts 'cliente removido!'

puts
puts 'Cache:'
puts Cache.listar
puts

puts
puts 'Limpar cache expirados:'
puts Cache.excluir_expirados
puts

puts
puts 'Cache:'
puts Cache.listar
puts
