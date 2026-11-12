"""Prepare self-contained modeling utilities from our earlier original stone asset."""

from pathlib import Path

root = Path(__file__).resolve().parent
src = (root.parent / "cave_guardian/build_cave_guardian.py").read_text(encoding="utf-8")
src = src[: src.index("# Compact lower body")]
src = src.replace("CG_", "CE_").replace("CG ", "CE ").replace("CaveGuardian", "CrystalElemental")
src = src.replace("Stone Sentinel", "Obsidian Sovereign").replace("7921", "93871")
src = src.replace(
    "[( .38,.42,.46),(.46,.49,.51),(.32,.36,.4),(.52,.55,.56)]",
    "[(.105,.10,.125),(.17,.16,.185),(.055,.06,.085),(.235,.22,.24)]",
)
src = src.replace(
    "[(.005,.32,.72),(.015,.62,.95),(.03,.8,1),(.006,.19,.48),(.1,.67,.91)]",
    "[(.28,.015,.63),(.63,.018,.48),(.92,.065,.40),(.105,.008,.25),(1,.32,.045)]",
)
src = (
    src.replace("Azure facet", "Prismatic facet")
    .replace("Cyan eyes", "Magenta eyes")
    .replace("(.005,.63,1),.2,4", "(.82,.025,.68),.2,3")
)
src = src.replace("ob['front_depth']=scale[1]/2", "ob['front_depth']=scale[1]/2")
(root / "geometry.py").write_text(src, encoding="utf-8")
