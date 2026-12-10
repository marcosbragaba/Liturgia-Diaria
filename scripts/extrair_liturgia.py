import json
import re
from datetime import datetime
from zoneinfo import ZoneInfo
import requests
from bs4 import BeautifulSoup


def limpar_texto(texto: str) -> str:
    return re.sub(r"\s+", " ", (texto or "")).strip()


def montar_secao_vazia() -> dict:
    return {"tituloPrincipal": "", "blocos": []}


def extrair_html(url: str) -> BeautifulSoup | None:
    headers = {
        "User-Agent": (
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
            "AppleWebKit/537.36 (KHTML, like Gecko) "
            "Chrome/124.0.0.0 Safari/537.36"
        ),
        "Accept-Language": "pt-BR,pt;q=0.9,en;q=0.8",
    }
    try:
        resp = requests.get(url, headers=headers, timeout=25)
        resp.raise_for_status()
        return BeautifulSoup(resp.text, "html.parser")
    except Exception as erro:
        print(f"Aviso ao acessar {url}: {erro}")
        return None


def parsear_blocos_texto(paragrafos: list[str], titulo_padrao: str) -> dict:
    limpos = [limpar_texto(p) for p in paragrafos if limpar_texto(p)]
    if not limpos:
        return montar_secao_vazia()

    blocos = []
    for linha in limpos:
        if linha.lower().startswith(("leitura d", "proclamação d", "proclamacao d")):
            blocos.append({"tipo": "proclamacao", "texto": linha})
        elif linha.startswith(("R.", "— Palavra", "- Palavra", "— Glória", "- Glória", "Glória a vós", "Graças a Deus", "Aleluia")):
            blocos.append({"tipo": "negrito", "texto": linha})
        else:
            blocos.append({"tipo": "texto", "texto": linha})

    return {
        "tituloPrincipal": titulo_padrao,
        "blocos": blocos,
    }


def extrair_liturgia_dia(data_local: datetime) -> dict:
    dia = data_local.strftime("%d")
    mes = data_local.strftime("%m")
    ano = data_local.strftime("%Y")
    data_iso = data_local.strftime("%Y-%m-%d")

    resultado = {
        "dataAtualizacao": data_iso,
        "primeiraLeitura": montar_secao_vazia(),
        "salmo": montar_secao_vazia(),
        "segundaLeitura": montar_secao_vazia(),
        "evangelho": montar_secao_vazia(),
    }

    url_cn = f"https://liturgia.cancaonova.com/pb/?sDia={dia}&sMes={mes}&sAno={ano}"
    soup = extrair_html(url_cn)

    if soup:
        # Tenta localizar abas ou seções litúrgicas no HTML
        candidatos = soup.select(
            ".entry-content p, .liturgia-conteudo p, article p, .tab-pane p"
        )
        textos = [limpar_texto(el.get_text(" ", strip=True)) for el in candidatos]
        textos = [t for t in textos if len(t) > 2]

        secao_atual = None
        coletados = {
            "primeiraLeitura": [],
            "salmo": [],
            "segundaLeitura": [],
            "evangelho": [],
        }

        for t in textos:
            low = t.lower()
            if "1ª leitura" in low or "primeira leitura" in low:
                secao_atual = "primeiraLeitura"
                continue
            if "salmo" in low and len(t) < 90:
                secao_atual = "salmo"
                continue
            if "2ª leitura" in low or "segunda leitura" in low:
                secao_atual = "segundaLeitura"
                continue
            if "evangelho" in low and len(t) < 90:
                secao_atual = "evangelho"
                continue

            if secao_atual:
                coletados[secao_atual].append(t)

        if coletados["primeiraLeitura"]:
            resultado["primeiraLeitura"] = parsear_blocos_texto(
                coletados["primeiraLeitura"], "Primeira Leitura"
            )
        if coletados["salmo"]:
            resultado["salmo"] = parsear_blocos_texto(
                coletados["salmo"], "Salmo Responsorial"
            )
        if coletados["segundaLeitura"]:
            resultado["segundaLeitura"] = parsear_blocos_texto(
                coletados["segundaLeitura"], "Segunda Leitura"
            )
        if coletados["evangelho"]:
            resultado["evangelho"] = parsear_blocos_texto(
                coletados["evangelho"], "Evangelho"
            )

    return resultado


def main() -> None:
    agora_sp = datetime.now(ZoneInfo("America/Sao_Paulo"))
    dados = extrair_liturgia_dia(agora_sp)

    with open("liturgia-diaria.json", "w", encoding="utf-8") as arquivo:
        json.dump(dados, arquivo, ensure_ascii=False, indent=2)

    print(f"Arquivo liturgia-diaria.json atualizado para {agora_sp.isoformat()}")


if __name__ == "__main__":
    main()
