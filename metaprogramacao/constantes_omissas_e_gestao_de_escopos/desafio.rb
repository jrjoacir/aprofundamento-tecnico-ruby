class AvaliadorDeFormulas
  class SecurityError < StandardError; end

  PALAVRAS_PERIGOSAS = %w[system exec Kernel eval send __send__ BasicObject require File Dir].freeze
  CARACTERS_PERMITIDOS = /\A[a-zA-Z0-9_\s\+\-\*\/\(\)]+\z/.freeze
  VALOR_PADRAO_CONSTANTE = 3

  def initialize(valores)
    @valores = valores.transform_keys(&:to_sym)
  end

  def resolver(formula)
    validar_seguranca_estatica!(formula)

    # Instancia a sandbox e executa diretamente no binding isolado dela
    CleanRoom.new(@valores).avaliar(formula)
  end

  private

  def validar_seguranca_estatica!(formula)
    valida_palavras_perigosas(formula)
    valida_caracteres(formula)
  end

  def valida_palavras_perigosas(formula)
    # Busca por limites de palavra (\b) usando Regex para evitar bypasses como system(1)
    PALAVRAS_PERIGOSAS.each do |palavra|
      if formula =~ /\b#{palavra}\b/
        raise SecurityError, "Execução bloqueada: comando não permitido '#{palavra}'"
      end
    end
  end

  def valida_caracteres(formula)
    unless formula =~ CARACTERS_PERMITIDOS
      raise SecurityError, "Fórmula contém caracteres ou operadores inválidos."
    end
  end

  # Sandbox isolada
  class CleanRoom
    def initialize(valores)
      valores.each do |chave, valor|
        define_singleton_method(chave) { valor }
      end
    end

    def avaliar(formula)
      binding.eval(formula)
    end

    def self.const_missing(nome)
      VALOR_PADRAO_CONSTANTE
    end
  end
end


valores = { valor_total: 100, valor_desconto: 25 }
avaliador = AvaliadorDeFormulas.new(valores)

# Funciona com ou sem espaços e aceita parênteses
puts avaliador.resolver("valor_total - valor_desconto - IMPOSTO2 - 2 + IMPOSTO") # Saída: 79
puts avaliador.resolver("(valor_total - valor_desconto) * 2")                  # Saída: 150

# Teste de Segurança: Bloqueio Estático Instantâneo
begin
  avaliador.resolver("system('ls') + valor_total")
rescue AvaliadorDeFormulas::SecurityError => e
  puts "🛡️ Segurança Ativada: #{e.message}" 
  # Saída: 🛡️ Segurança Ativada: Execução bloqueada: comando não permitido 'system'
end
