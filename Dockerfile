FROM python:3.12-slim

WORKDIR /app

# A aplicação usa apenas a biblioteca padrão, sem dependências de execução externas.
COPY loja/ ./loja/
COPY dados/ ./dados/

CMD ["python", "-m", "loja"]
