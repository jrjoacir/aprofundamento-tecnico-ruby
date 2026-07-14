class MapeadorDeDados
  def initialize(dados)
    @dados = dados
  end

  def method_missing(nome_metodo, *argumentos, &bloco)
    return super unless @dados.key?(nome_metodo)

    # Cria método dentro do objeto e invoca na sequência
    define_singleton_method(nome_metodo) { @dados[nome_metodo] }
    send(nome_metodo)
  end

  def respond_to_missing?(nome_metodo, incluir_privado = false)
    dados.key?(nome_metodo) || super
  end
end

clientes = [
  {
    id: 1,
    nome: 'Cliente 1',
    data_da_primeira_compra: '01/01/2026',
    data_da_ultima_compra: '12/06/2026'
  },
  {
    id: 2,
    nome: 'Cliente 2',
    data_da_primeira_compra: '29/09/2025',
    data_da_ultima_compra: '03/03/2026'
  },
  {
    id: 3,
    nome: 'Cliente 3',
    data_da_primeira_compra: nil,
    data_da_ultima_compra: nil
  }
]

resultado = clientes.map do |cliente|
  mapeador = MapeadorDeDados.new(cliente)
  "id: #{mapeador.id} - nome: #{mapeador.nome} - primeira compra: #{mapeador.data_da_primeira_compra} - última compra: #{mapeador.data_da_ultima_compra}"
end

puts resultado
