class Cache
  class << self
    def meu_cache
      @meu_cache ||= {}
    end

    def escrever(chave, tempo_expiracao_segundos)
      meu_cache.merge!(
        chave => { resultado: yield, expira_em: Time.now + tempo_expiracao_segundos } 
      )
      meu_cache.dig(chave, :resultado)
    end

    def ler(chave, tempo_expiracao_segundos: 0)
      cache = meu_cache[chave]
      tempo_expiracao = cache && cache[:expira_em]
      resultado = cache && cache[:resultado]
      
      return resultado if tempo_expiracao && tempo_expiracao >= Time.now

      escrever(chave, tempo_expiracao_segundos) { yield }
    end

    def listar
      meu_cache
    end

    def excluir_expirados
      now = Time.now
      meu_cache.delete_if { |_, valor| valor[:expira_em] < now }
    end

    def expirar(chave)
      meu_cache.delete(chave)
    end
  end
end
