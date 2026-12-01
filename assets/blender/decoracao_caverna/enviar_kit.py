"""Publica o kit de decoração da caverna; a credencial permanece no .env.local."""

import json
import time
import uuid
from pathlib import Path
from urllib import request, error


def enviar_kit():
    pasta = Path(__file__).resolve().parent
    raiz = pasta.parents[2]
    configuracao = {}
    for linha in (raiz / ".env.local").read_text(encoding="utf-8-sig").splitlines():
        if linha.strip() and not linha.lstrip().startswith("#") and "=" in linha:
            nome, valor = linha.split("=", 1)
            configuracao[nome.strip()] = valor.strip().strip("\"'")
    chave = configuracao.get("ROBLOX_CHAVE_API", "")
    usuario = configuracao.get("ROBLOX_ID_USUARIO", "")
    grupo = configuracao.get("ROBLOX_ID_GRUPO", "")
    if not chave or bool(usuario) == bool(grupo):
        raise SystemExit("Credencial/proprietario ausente ou ambiguo no .env.local.")
    proprietario = {"groupId": grupo} if grupo else {"userId": usuario}
    manifesto = pasta / "importacao.json"

    def consultar(caminho, corpo=None, tipo=None):
        cabecalhos = {"x-api-key": chave}
        if tipo:
            cabecalhos["Content-Type"] = tipo
        requisicao = request.Request(
            "https://apis.roblox.com/assets/v1/" + caminho, data=corpo, headers=cabecalhos
        )
        try:
            with request.urlopen(requisicao, timeout=60) as resposta:
                return json.load(resposta)
        except error.HTTPError as falha:
            print(
                "HTTP",
                falha.code,
                falha.read().decode(errors="replace").replace(chave, "[REMOVIDO]")[:400],
            )
            raise SystemExit(1) from None
        except error.URLError:
            raise SystemExit("Falha de conexao; retome pelo manifesto.") from None

    if manifesto.exists():
        resultado = json.loads(manifesto.read_text())
    else:
        limite = "KitDecoracaoCaverna" + uuid.uuid4().hex
        metadados = {
            "assetType": "Model",
            "displayName": "Decoracao da Caverna - Kit Autoral",
            "description": "Cristais, musgo, rochas, estalactites e estalagmites autorais para a caverna.",
            "creationContext": {"creator": proprietario},
        }
        corpo = (
            f'--{limite}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n'
            + json.dumps(metadados)
            + f'\r\n--{limite}\r\nContent-Disposition: form-data; name="fileContent"; filename="KitDecoracaoCaverna.fbx"\r\nContent-Type: model/fbx\r\n\r\n'
        ).encode()
        corpo += (pasta / "KitDecoracaoCaverna.fbx").read_bytes() + f"\r\n--{limite}--\r\n".encode()
        resposta = consultar("assets", corpo, "multipart/form-data; boundary=" + limite)
        resultado = {"operacao": resposta["path"]}
        manifesto.write_text(json.dumps(resultado, indent=2))
    for tentativa in range(36):
        resposta = consultar(resultado["operacao"])
        if resposta.get("done"):
            resultado.update(
                concluido=True,
                id_asset=resposta.get("response", {}).get("assetId"),
                erro=resposta.get("error"),
            )
            manifesto.write_text(json.dumps(resultado, indent=2))
            print(json.dumps(resultado))
            return
        time.sleep(3)
    print("Operacao pendente; manifesto salvo.")


if __name__ == "__main__":
    enviar_kit()
