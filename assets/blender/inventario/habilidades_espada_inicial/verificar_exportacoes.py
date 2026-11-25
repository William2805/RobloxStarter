"""Valida os clipes exportados sem carregar o jogo ou reproduzir animações."""

import math
from pathlib import Path
import xml.etree.ElementTree as xml

esperados = {
    "AvancoOnda": (0.46, False, {}),
    "SequenciaOnda": (1.3, False, {f"Corte{i}": i * 0.26 for i in range(1, 6)}),
    "RecuperacaoOnda": (1, False, {}),
    "PreparacaoRapida": (0.8, True, {}),
    "DisparoRapido": (0.35, False, {"Avancar": 0, "Recuperar": 0.2}),
    "CorteVendaval": (0.5, False, {"Lancar": 0.25}),
}


def validar_arquivo(nome, duracao, repeticao, marcadores_esperados):
    raiz = xml.parse(Path(__file__).resolve().parent / f"{nome}.rbxmx").getroot()
    sequencia = next(item for item in raiz.iter("Item") if item.get("class") == "KeyframeSequence")
    repeticao_exportada = next(item.text for item in sequencia.find("Properties") if item.get("name") == "Loop")
    assert repeticao_exportada == str(repeticao).lower(), nome
    quadros = [item for item in sequencia if item.get("class") == "Keyframe"]
    tempos = []
    marcadores = {}
    for quadro in quadros:
        tempo = float(next(item.text for item in quadro.find("Properties") if item.get("name") == "Time"))
        tempos.append(tempo)
        poses = [item for item in quadro.iter("Item") if item.get("class") == "Pose"]
        assert len(poses) == 7, nome
        for matriz in quadro.iter("CoordinateFrame"):
            valores = {item.tag: float(item.text) for item in matriz}
            assert all(math.isfinite(valor) for valor in valores.values()), nome
            for coluna in range(3):
                for outra in range(3):
                    produto = sum(valores[f"R{linha}{coluna}"] * valores[f"R{linha}{outra}"] for linha in range(3))
                    assert abs(produto - int(coluna == outra)) < 0.00001, nome
        for marcador in (item for item in quadro.iter("Item") if item.get("class") == "KeyframeMarker"):
            nome_marcador = next(item.text for item in marcador.find("Properties") if item.get("name") == "Name")
            marcadores[nome_marcador] = tempo
    assert tempos == sorted(set(tempos)) and tempos[0] == 0, nome
    assert math.isclose(tempos[-1], duracao), nome
    assert marcadores.keys() == marcadores_esperados.keys(), nome
    for marcador, tempo in marcadores_esperados.items():
        assert math.isclose(marcadores[marcador], tempo), (nome, marcador)
    print(f"PASS {nome}: {len(quadros)} quadros; {duracao}s; matrizes e marcadores válidos")


for nome, especificacao in esperados.items():
    validar_arquivo(nome, *especificacao)
