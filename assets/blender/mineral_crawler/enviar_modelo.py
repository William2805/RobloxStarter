"""Envia o rig pelo Open Cloud sem registrar credenciais. Executar fora do Studio."""

import json
import time
import uuid
import sys
from pathlib import Path
from urllib import request, error


def enviar_modelo(nome_clipe=None):
    pasta = Path(__file__).resolve().parent
    raiz = pasta.parents[2]
    configuracao = {}
    for linha in (raiz / ".env.local").read_text(encoding="utf-8-sig").splitlines():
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
    arquivo = (
        pasta
        / "animations"
        / ("MineralCrawler_" + nome_clipe + ".rbxmx" if nome_clipe else "MineralCrawler_Rig.fbx")
    )
    manifesto = pasta / (
        "importacao_" + nome_clipe + ".json" if nome_clipe else "importacao_open_cloud.json"
    )
    limite = "RobloxLocal" + uuid.uuid4().hex
    metadados = {
        "assetType": "Animation" if nome_clipe else "Model",
        "displayName": "MineralCrawler " + (nome_clipe or "Rig"),
        "description": "Criatura original MineralCrawler com rig para o projeto Roube uma Masmorra.",
        "creationContext": {"creator": proprietario},
    }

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
            print("OPEN_CLOUD_HTTP_ERRO", falha.code)
            try:
                detalhes = json.loads(falha.read())
                mensagem = detalhes.get("message", "")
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
    else:
        corpo = (
            f'--{limite}\r\nContent-Disposition: form-data; name="request"\r\n'
            "Content-Type: application/json\r\n\r\n"
            + json.dumps(metadados)
            + f'\r\n--{limite}\r\nContent-Disposition: form-data; name="fileContent"; '
            f'filename="{arquivo.name}"\r\nContent-Type: '
            + ("model/x-rbxm" if nome_clipe else "model/fbx")
            + "\r\n\r\n"
        ).encode()
        corpo += arquivo.read_bytes() + f"\r\n--{limite}--\r\n".encode()
        resposta = consultar("assets", corpo, "multipart/form-data; boundary=" + limite)
        resultado = {"operacao": resposta["path"], "arquivo": str(arquivo.relative_to(raiz))}
        manifesto.write_text(json.dumps(resultado, indent=2), encoding="utf-8")
    for tentativa in range(24):
        resposta = consultar(resultado["operacao"])
        if resposta.get("done"):
            resultado["concluido"] = True
            resultado["id_asset"] = resposta.get("response", {}).get("assetId")
            resultado["erro"] = resposta.get("error")
            manifesto.write_text(json.dumps(resultado, indent=2), encoding="utf-8")
            print(json.dumps(resultado))
            return
        time.sleep(5)
    print("Upload pendente; operacao salva no manifesto para retomada sem duplicar assets.")


if __name__ == "__main__":
    if "--animacoes" in sys.argv:
        for clipe in ["Idle", "Walk", "Attack", "Death"]:
            enviar_modelo(clipe)
    else:
        enviar_modelo()
