#!/usr/bin/env python3
"""
Gera dist/OlhoDeAnimador.rbxmx a partir da pasta plugin/.

Estrutura gerada:
  Script "OlhoDeAnimador"         (plugin/init.server.lua)
    ModuleScript "Interface"      (plugin/Interface.lua)
    Folder "Modulos"
      ModuleScript <nome>         (plugin/Modulos/<nome>.lua)

Uso: python3 ferramentas/gerar_rbxmx.py
"""
import pathlib

RAIZ = pathlib.Path(__file__).resolve().parent.parent
PLUGIN = RAIZ / "plugin"
SAIDA = RAIZ / "dist" / "OlhoDeAnimador.rbxmx"

ORDEM_MODULOS = [
    "Api", "Config", "Util", "Leitor", "Esqueleto", "Cena3D", "Quadros", "Player",
    "Curvas", "Rastro", "Fantasma", "Velocidade", "Comparar", "Relatorio",
]

_ref = 0


def novo_ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:08X}"


def esc(texto):
    return texto.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def cdata(texto):
    return "<![CDATA[" + texto.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item_script(classe, nome, fonte, filhos=""):
    return (
        f'<Item class="{classe}" referent="{novo_ref()}">'
        f"<Properties>"
        f'<string name="Name">{esc(nome)}</string>'
        f'<ProtectedString name="Source">{cdata(fonte)}</ProtectedString>'
        f"</Properties>{filhos}</Item>"
    )


def item_pasta(nome, filhos):
    return (
        f'<Item class="Folder" referent="{novo_ref()}">'
        f'<Properties><string name="Name">{esc(nome)}</string></Properties>{filhos}</Item>'
    )


def ler(caminho):
    return caminho.read_text(encoding="utf-8")


def main():
    arquivos = {p.stem: p for p in (PLUGIN / "Modulos").glob("*.lua")}
    faltando = [n for n in ORDEM_MODULOS if n not in arquivos]
    extras = sorted(n for n in arquivos if n not in ORDEM_MODULOS)
    if faltando:
        raise SystemExit(f"Faltam módulos: {faltando}")
    modulos = "".join(item_script("ModuleScript", n, ler(arquivos[n])) for n in ORDEM_MODULOS + extras)
    filhos = item_script("ModuleScript", "Interface", ler(PLUGIN / "Interface.lua")) + item_pasta("Modulos", modulos)
    principal = item_script("Script", "OlhoDeAnimador", ler(PLUGIN / "init.server.lua"), filhos)
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        "<External>null</External><External>nil</External>"
        f"{principal}</roblox>"
    )
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    SAIDA.write_text(xml, encoding="utf-8")
    print(f"Gerado {SAIDA.relative_to(RAIZ)} ({len(xml)} bytes, {len(ORDEM_MODULOS) + len(extras)} módulos)")


if __name__ == "__main__":
    main()
