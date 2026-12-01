"""Publica os .rbxmx de reação do Elemental pelo Open Cloud sem exibir credenciais.

Uso: python enviar_reacoes.py Reacao_Golpe_Esquerda Reacao_Golpe_Direita
Cada envio grava publicacao_<Nome>.json; reexecutar retoma a operação sem duplicar o asset.
"""

import json
import sys
import time
import uuid
from pathlib import Path
from urllib import error, request

PASTA = Path(__file__).resolve().parent
RAIZ = PASTA.parents[2].parent


def carregar_configuracao():
    configuracao = {}
    for linha in (RAIZ / ".env.local").read_text(encoding="utf-8-sig").splitlines():
        linha = linha.strip()
        if linha and not linha.startswith("#") and "=" in linha:
            nome, valor = linha.split("=", 1)
            configuracao[nome.strip()] = valor.strip().strip("\"'")
    chave = configuracao.get("ROBLOX_CHAVE_API", "")
    usuario = configuracao.get("ROBLOX_ID_USUARIO", "")
    grupo = configuracao.get("ROBLOX_ID_GRUPO", "")
    if not chave or bool(usuario) == bool(grupo):
        raise SystemExit("Preencha a chave e apenas um proprietario no .env.local.")
    proprietario = {"groupId": grupo} if grupo else {"userId": usuario}
    if not next(iter(proprietario.values())).isdigit():
        raise SystemExit("O ID do proprietario deve conter apenas numeros.")
    return chave, proprietario


def enviar(nome, chave, proprietario):
    arquivo = PASTA / (nome + ".rbxmx")
    manifesto = PASTA / ("publicacao_" + nome + ".json")

    def consultar(caminho, corpo=None, tipo=None):
        cabecalhos = {"x-api-key": chave}
        if tipo:
            cabecalhos["Content-Type"] = tipo
        requisicao = request.Request(
            "https://apis.roblox.com/assets/v1/" + caminho, data=corpo, headers=cabecalhos
        )
        try:
            with request.urlopen(requisicao, timeout=120) as resposta:
                return json.load(resposta)
        except error.HTTPError as falha:
            print("OPEN_CLOUD_HTTP_ERRO", falha.code)
            try:
                mensagem = json.loads(falha.read()).get("message", "")
                if mensagem:
                    print(str(mensagem).replace(chave, "[REMOVIDO]")[:500])
            except (ValueError, AttributeError):
                pass
            raise SystemExit(1) from None
        except error.URLError:
            print("OPEN_CLOUD_ERRO_CONEXAO")
            raise SystemExit(1) from None

    if manifesto.exists():
        resultado = json.loads(manifesto.read_text(encoding="utf-8"))
        if resultado.get("id_asset"):
            print(json.dumps(resultado))
            return
    else:
        limite = "RobloxLocal" + uuid.uuid4().hex
        metadados = {
            "assetType": "Animation",
            "displayName": "Elemental_" + nome,
            "description": "Reação a golpe do Elemental da Caverna.",
            "creationContext": {"creator": proprietario},
        }
        corpo = (
            f'--{limite}\r\nContent-Disposition: form-data; name="request"\r\n'
            "Content-Type: application/json\r\n\r\n"
            + json.dumps(metadados)
            + f'\r\n--{limite}\r\nContent-Disposition: form-data; name="fileContent"; '
            f'filename="{arquivo.name}"\r\nContent-Type: model/x-rbxm\r\n\r\n'
        ).encode()
        corpo += arquivo.read_bytes() + f"\r\n--{limite}--\r\n".encode()
        resposta = consultar("assets", corpo, "multipart/form-data; boundary=" + limite)
        resultado = {"operacao": resposta["path"], "arquivo": arquivo.name}
        manifesto.write_text(json.dumps(resultado, indent=2), encoding="utf-8")
    for _ in range(36):
        resposta = consultar(resultado["operacao"])
        if resposta.get("done"):
            resultado["id_asset"] = resposta.get("response", {}).get("assetId")
            resultado["erro"] = resposta.get("error")
            manifesto.write_text(json.dumps(resultado, indent=2), encoding="utf-8")
            print(json.dumps(resultado))
            return
        time.sleep(5)
    print("Upload pendente; reexecute para retomar.")


if __name__ == "__main__":
    chave, proprietario = carregar_configuracao()
    for nome in sys.argv[1:]:
        enviar(nome, chave, proprietario)
