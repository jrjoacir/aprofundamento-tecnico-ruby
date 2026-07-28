module Escola
  class Professor
    def initialize(nome)
      @nome = nome
    end
  end

  class Aluno
    def initialize(nome)
      @nome = nome
    end
  end

  module Curso
    class Matematica
      def initialize(descricao)
        @descricao = descricao
      end
    end

    def self.const_missing(nome_constante)
      Object.const_set(
        nome_constante,
        Class.new { def initialize(nome); @nome = nome; end }
      )
    end
  end

  module Mock
    def self.const_missing(nome_constante)
      Object.const_set(
        nome_constante,
        new_class
      )
    end

    def self.new_class
      Class.new do
        def initialize(nome); @nome = nome; end

        def method_missing(nome_metodo, *args, &block)
          puts "Método #{nome_metodo} mockado!"
        end

        def respond_to_missing?(nome_metodo, incluir_privado = false); true; end
      end
    end
  end

  def self.const_missing(nome_constante)
    "A constante Escola::#{nome_constante} não existe"
  end
end

puts Escola::Professor.new('p1')
puts Escola::Aluno.new('a1')
puts Escola::Aula
puts Escola::Curso::Matematica.new('materia de exatas')
puts Escola::Curso::Portugues.new('teste')

puts teste = Escola::Mock::Teste.new(123)
puts teste.metodo_inexistente


class Pais
  def initialize(nome, area_km2, nu_habitantes)
    @nome = nome
    @area_km2 = area_km2
    @nu_habitantes = nu_habitantes
  end

  def capturar
    var_cap_1 = 'oi'
    var_cap_2 = 'tchau'
    binding
  end
end

captura = Pais.new('Brasil', 0, 205_000_000).capturar

puts eval('@nome', captura)
puts eval('@area_km2', captura)
puts eval('@nu_habitantes', captura)
puts captura.receiver
puts
puts captura.source_location
puts
puts captura.local_variables



class AvaliadorDeFormulas# < BasicObject
  OPERADORES = ['+', '-', '*', '/']
  #IMPOSTO = 1

  def initialize(valores)
    @valores = valores.transform_keys(&:to_sym)
  end

  def resolver(formula)
    validar(formula)

    bind = ::Kernel.binding
    @valores.each { |k, v| bind.local_variable_set(k, v) }
    
    bind.eval(formula)
  end

  private

  def validar(formula)
    i = :fator

    formula.strip.split do |f|
      if i == :fator
        puts "Fator: #{f}"
        raise 'Valor precisa ser numérico' unless @valores[f.to_sym].is_a?(::Numeric)
        i = :operador
      else
        raise 'Operador inválido' unless OPERADORES.include?(f)
        i = :fator
      end
    end
  end

  def const_missing(nome)
    return 0
  end
end

valores = { altura: 8, largura: 7 }
avaliador = AvaliadorDeFormulas.new(valores)
puts
puts avaliador.resolver('altura * largura')


valores = { valor_total: 100, valor_desconto: 25 }
avaliador = AvaliadorDeFormulas.new(valores)
puts
puts avaliador.resolver('valor_total - valor_desconto')


puts avaliador.resolver('valor_total - valor_desconto * IMPOSTO')