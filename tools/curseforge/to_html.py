"""Description CurseForge : Markdown simple (page.md, après « <!-- description --> ») vers le HTML de l'éditeur de
l'espace auteur (titres, paragraphes, listes, tableaux, gras, italique, code, liens, trait).

    python -X utf8 tools/curseforge/to_html.py tools/curseforge/page.md > description.html
"""
import html
import re
import sys

MARK = "<!-- description -->"


def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"(?<![*\w])\*([^*]+)\*(?![*\w])", r"<em>\1</em>", t)
    t = re.sub(r"\[([^\]]+)\]\((https://[^)\s]+)\)", r'<a href="\2">\1</a>', t)
    return t


def cells(line):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def convert(md):
    out, para, lst, table = [], [], None, None

    def flush():
        nonlocal para, lst, table
        if para:
            out.append("<p>" + inline(" ".join(para)) + "</p>")
            para = []
        if lst:
            tag, items = lst
            out.append(f"<{tag}>" + "".join(f"<li><p>{inline(i)}</p></li>" for i in items) + f"</{tag}>")
            lst = None
        if table:
            head, rows = table[0], table[1:]
            h = "<tr>" + "".join(f"<th><p>{inline(c)}</p></th>" for c in head) + "</tr>"
            b = "".join("<tr>" + "".join(f"<td><p>{inline(c)}</p></td>" for c in r) + "</tr>" for r in rows)
            out.append(f"<table><tbody>{h}{b}</tbody></table>")
            table = None

    for raw in md.splitlines():
        line = raw.rstrip()
        m_h = re.match(r"^(#{1,3}) (.+)$", line)
        m_ul = re.match(r"^- (.+)$", line)
        m_ol = re.match(r"^\d+\. (.+)$", line)
        if not line.strip():
            flush()
        elif line.strip() == "---":
            flush(); out.append("<hr>")
        elif m_h:
            flush(); n = len(m_h.group(1)); out.append(f"<h{n}>{inline(m_h.group(2))}</h{n}>")
        elif line.startswith("|"):
            if para or lst:
                flush()
            if re.match(r"^\|[\s:|-]+\|$", line):
                continue  # ligne de séparation de l'en-tête
            table = (table or []) + [cells(line)]
        elif m_ul or m_ol:
            tag = "ul" if m_ul else "ol"
            if para or table or (lst and lst[0] != tag):
                flush()
            lst = lst or (tag, [])
            lst[1].append((m_ul or m_ol).group(1))
        else:
            if lst or table:
                flush()
            para.append(line.strip())
    flush()
    return "".join(out)


if __name__ == "__main__":
    text = open(sys.argv[1], encoding="utf-8").read()
    if MARK in text:
        text = text.split(MARK, 1)[1]
    sys.stdout.write(convert(text))
