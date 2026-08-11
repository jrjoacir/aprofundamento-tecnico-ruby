class Cliente
  attr_reader :id, :nome, :documento

  def initialize(id: rand(999), nome:, documento:)
    @id = id
    @nome = nome
    @documento = documento
  end

  def to_h
    {
      id: id,
      nome: nome,
      documento: documento
    }
  end
end


class BaseDadosCliente
  @@clientes = {}

  def self.clientes
    @@clientes
  end
end

module RepositorioCliente
  class << self
    def criar(cliente)
      BaseDadosCliente.clientes.merge!(cliente.id => {id: cliente.id, nome: cliente.nome, documento: cliente.documento, criado_em: Time.now})
      buscar(cliente.id)
    end

    def buscar(id)
      cliente = BaseDadosCliente.clientes[id]
      Cliente.new(id: cliente[:id], nome: cliente[:nome], documento: cliente[:documento])
    end

    def atualizar(id, atributos)
      cliente = buscar(id)
      cliente_atualizado = BaseDadosCliente.clientes[cliente.id].merge!({ nome: atributos[:nome] || cliente.nome, documento: atributos[:documento] || cliente.documento, atualizado_em: Time.now})
      Cliente.new(id: cliente_atualizado[:id], nome: cliente_atualizado[:nome], documento: cliente_atualizado[:documento])
    end

    def listar
      BaseDadosCliente.clientes.map do |id, cliente|
        Cliente.new(id: cliente[:id], nome: cliente[:nome], documento: cliente[:documento])
      end
    end
  end
end


class ControllerCliente
  class << self
    def exibir(id)
      Cache.ler(id, tempo_expiracao_segundos: 3000) do
        cliente = RepositorioCliente.buscar(id)
        cliente.to_h
      end
    end

    def atualizar(id, params)
      Cache.escrever(id, 3000) { RepositorioCliente.atualizar(id, params).to_h }
    end
  end
end