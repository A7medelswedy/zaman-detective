import json

LOCKED = {
    "prehistoric": {
        "oba": "عندي كلام... بس مش دلوقتي. دوّر حوالين النار، وارجع.",
        "tita": "قلبي خايف. لما تعرف أكتر، تعال اسألني.",
        "mimo": "فيه حاجة شفتها... هاقولها لما تلاقي حاجة تانية.",
        "kabo": "الكلام من غير أثر ريح. هات أثر، وارجع.",
        "sosa": "في صدري كلام يا ابني، لم يأتِ وقته. اعرف أكثر ثم ارجع إليّ.",
        "ramo": "عندي ما أقوله، لا الآن. هات ما يُرى بالعين.",
        "gaba": "الضيف لا يتكلم أولاً. اعرف من يكذب، ثم ارجع إليّ.",
    },
    "pharaonic": {
        "senenmut": "للحديث بقية، لكن ليس قبل أن أرى ما بيدك. عُد لاحقاً.",
        "neferet": "في قلبي أمر لا أقدر عليه الآن. ابحث أكثر، ثم ارجع.",
        "bata": "عندي كلام يا سيدي لكني خائف. اكشف من لا يصدق، ثم ارجع إليّ.",
        "hori": "قد أزيد على قولي، حين تأتيني بشيء أثبت من الظن.",
        "meryt": "عندي خبر يا ولدي، لكن لم يحن وقته. اعرف أكثر وارجع إليّ.",
        "khenti": "ماعت لا تُستعجل. اجمع البينة ثم عُد إليّ.",
        "ptahmose": "ربما تذكرت شيئاً لاحقاً يا سيدي. عُد حين تعرف أكثر.",
    },
    "fatimid": {
        "tariq": "الكلام له ثمن يا ابن الكرام. هات دليلاً وارجع لي.",
        "umm_hamdan": "لسه في قلبي حكاية يا ضنايا. دوّر شوية وارجع لي.",
        "ayyub": "عندي ما لم يُكتب بعد. ائتني ببينة، ثم عُد.",
        "hasan": "الحكاية لها بقية يا صاحبي. اعرف أكتر وارجع لي.",
        "qadi_ibrahim": "لا يُسمع القول بغير بيّنة. اجمعها ثم ارجع.",
        "nassim": "عندي كلام لم أزنه بعد. هات ما يثبت، ثم ارجع.",
    },
}

for era, lines in LOCKED.items():
    path = "game/data/offline/%s.json" % era
    raw = open(path, "rb").read().decode("utf-8")
    assert '"locked"' not in raw
    nl = "\r\n" if "\r\n" in raw else "\n"
    i = raw.index('"exhausted"')
    start = raw.rindex(nl, 0, i) + len(nl)
    ind = raw[start:i]
    block = json.dumps(lines, ensure_ascii=False, indent=len(ind))
    block = nl.join(ind + l if n else l for n, l in enumerate(block.split("\n")))
    raw = raw[:start] + ind + '"locked": ' + block + "," + nl + raw[start:]
    d = json.loads(raw)
    assert set(d["locked"]) == set(d["exhausted"]), era
    open(path, "wb").write(raw.encode("utf-8"))
    print(era, "ok")
