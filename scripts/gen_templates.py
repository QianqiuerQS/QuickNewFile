#!/usr/bin/env python3
"""Generates minimal spec-compliant blank Office/document templates into an output directory."""

import os
import struct
import subprocess
import sys
import zipfile


def write_textutil_template(fmt: str, out_path: str) -> None:
    subprocess.run(
        ["/usr/bin/textutil", "-stdin", "-format", "txt", "-convert", fmt, "-output", out_path],
        input=b"",
        check=True,
    )


def write_xlsx(out_path: str) -> None:
    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(
            "[Content_Types].xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
            "</Types>",
        )
        z.writestr(
            "_rels/.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "xl/workbook.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>'
            "</workbook>",
        )
        z.writestr(
            "xl/_rels/workbook.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
            '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "xl/styles.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
            '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
            '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>'
            "</styleSheet>",
        )
        z.writestr(
            "xl/worksheets/sheet1.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData/></worksheet>',
        )


def write_pptx(out_path: str) -> None:
    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(
            "[Content_Types].xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>'
            '<Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>'
            '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>'
            '<Override PartName="/ppt/slides/slide1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>'
            '<Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>'
            "</Types>",
        )
        z.writestr(
            "_rels/.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "ppt/presentation.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
            'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
            '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
            '<p:sldIdLst><p:sldId id="256" r:id="rId2"/></p:sldIdLst>'
            '<p:sldSz cx="12192000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>'
            "</p:presentation>",
        )
        z.writestr(
            "ppt/_rels/presentation.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>'
            '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>'
            '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="theme/theme1.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "ppt/slideMasters/slideMaster1.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
            'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
            '<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>'
            '<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>'
            '<p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
            "</p:sldMaster>",
        )
        z.writestr(
            "ppt/slideMasters/_rels/slideMaster1.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
            '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "ppt/slideLayouts/slideLayout1.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
            'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank">'
            '<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>'
            "</p:sldLayout>",
        )
        z.writestr(
            "ppt/slideLayouts/_rels/slideLayout1.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "ppt/slides/slide1.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
            'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
            '<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>'
            "</p:sld>",
        )
        z.writestr(
            "ppt/slides/_rels/slide1.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
            "</Relationships>",
        )
        z.writestr(
            "ppt/theme/theme1.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Office Theme">'
            '<a:themeElements><a:clrScheme name="Office">'
            '<a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1>'
            '<a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1>'
            '<a:dk2><a:srgbClr val="44546A"/></a:dk2>'
            '<a:lt2><a:srgbClr val="E7E6E6"/></a:lt2>'
            '<a:accent1><a:srgbClr val="4472C4"/></a:accent1>'
            '<a:accent2><a:srgbClr val="ED7D31"/></a:accent2>'
            '<a:accent3><a:srgbClr val="A5A5A5"/></a:accent3>'
            '<a:accent4><a:srgbClr val="FFC000"/></a:accent4>'
            '<a:accent5><a:srgbClr val="5B9BD5"/></a:accent5>'
            '<a:accent6><a:srgbClr val="70AD47"/></a:accent6>'
            '<a:hlink><a:srgbClr val="0563C1"/></a:hlink>'
            '<a:folHlink><a:srgbClr val="954F72"/></a:folHlink>'
            "</a:clrScheme>"
            '<a:fontScheme name="Office">'
            '<a:majorFont><a:latin typeface="Calibri Light"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont>'
            '<a:minorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont>'
            "</a:fontScheme>"
            '<a:fmtScheme name="Office">'
            '<a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst>'
            '<a:lnStyleLst><a:ln w="6350"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="12700"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="19050"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst>'
            '<a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst>'
            '<a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst>'
            "</a:fmtScheme></a:themeElements></a:theme>",
        )


def build_ole2(streams, root_clsid: bytes = b"\x00" * 16) -> bytes:
    sec = 512
    end_of_chain = 0xFFFFFFFE
    free_sect = 0xFFFFFFFF
    fat_sect = 0xFFFFFFFD
    no_stream = 0xFFFFFFFF

    padded = []
    for _, data in streams:
        p = data + (b"\x00" * max(0, 4096 - len(data)))
        rem = len(p) % sec
        if rem:
            p += b"\x00" * (sec - rem)
        padded.append(p)

    fat_entries = [end_of_chain]
    stream_starts = []
    cur_sec = 1
    for p in padded:
        nsecs = len(p) // sec
        stream_starts.append(cur_sec)
        for i in range(nsecs):
            fat_entries.append(cur_sec + i + 1 if i + 1 < nsecs else end_of_chain)
        cur_sec += nsecs

    fat_sec = cur_sec
    fat_entries.append(fat_sect)
    while len(fat_entries) < 128:
        fat_entries.append(free_sect)

    header = bytearray(512)
    header[0:8] = b"\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1"
    struct.pack_into("<HHHHHH", header, 24, 0x003E, 0x0003, 0xFFFE, 0x0009, 0x0006, 0x0000)
    struct.pack_into("<IIIIII", header, 44, 1, 0, 0, 4096, end_of_chain, 0)
    struct.pack_into("<II", header, 68, end_of_chain, 0)
    difat = [fat_sec] + [free_sect] * 108
    struct.pack_into("<109I", header, 76, *difat)

    def make_dir(name_str: str, obj_type: int, left: int, right: int, child: int, start_sec: int, size: int, clsid: bytes = b"\x00" * 16) -> bytes:
        e = bytearray(128)
        if name_str:
            enc = (name_str + "\x00").encode("utf-16-le")
            e[0 : len(enc)] = enc
            struct.pack_into("<H", e, 64, len(enc))
        e[66] = obj_type
        e[67] = 1
        struct.pack_into("<III", e, 68, left, right, child)
        e[80:96] = clsid
        struct.pack_into("<II", e, 116, start_sec, size)
        return bytes(e)

    if len(streams) == 1:
        entries = [
            make_dir("Root Entry", 5, no_stream, no_stream, 1, end_of_chain, 0, root_clsid),
            make_dir(streams[0][0], 2, no_stream, no_stream, no_stream, stream_starts[0], len(streams[0][1])),
            make_dir("", 0, no_stream, no_stream, no_stream, 0, 0),
            make_dir("", 0, no_stream, no_stream, no_stream, 0, 0),
        ]
    elif len(streams) == 3:
        # Balanced 3-node directory tree (caller orders streams so [0] < [1] < [2])
        entries = [
            make_dir("Root Entry", 5, no_stream, no_stream, 2, end_of_chain, 0, root_clsid),
            make_dir(streams[0][0], 2, no_stream, no_stream, no_stream, stream_starts[0], len(streams[0][1])),
            make_dir(streams[1][0], 2, 1, 3, no_stream, stream_starts[1], len(streams[1][1])),
            make_dir(streams[2][0], 2, no_stream, no_stream, no_stream, stream_starts[2], len(streams[2][1])),
        ]
    else:
        raise ValueError("Unsupported stream count")

    return bytes(header) + b"".join(entries) + b"".join(padded) + struct.pack("<128I", *fat_entries)


def write_xls(out_path: str) -> None:
    def biff_rec(rec_id: int, payload: bytes) -> bytes:
        return struct.pack("<HH", rec_id, len(payload)) + payload

    wb_prefix = (
        biff_rec(0x0809, struct.pack("<HHHHII", 0x0600, 0x0005, 0x0DBB, 0x07CC, 0, 0))
        + biff_rec(0x0042, struct.pack("<H", 0x04B0))
        + biff_rec(0x003D, struct.pack("<HHHHHHBBH", 0, 0, 0x4000, 0x2000, 0x0038, 1, 0, 0, 0))
    )
    sheet_name = b"\x06\x00Sheet1"
    wb_eof = biff_rec(0x000A, b"")
    sheet_bof_pos = len(wb_prefix) + (4 + 2 + len(sheet_name)) + len(wb_eof)
    bound_sheet = biff_rec(0x0085, struct.pack("<IH", sheet_bof_pos, 0x0000) + sheet_name)
    sheet_stream = (
        biff_rec(0x0809, struct.pack("<HHHHII", 0x0600, 0x0010, 0x0DBB, 0x07CC, 0, 0))
        + biff_rec(0x0200, struct.pack("<IIHH", 0, 0, 0, 0))
        + biff_rec(0x000A, b"")
    )
    xls_bytes = build_ole2([("Workbook", wb_prefix + bound_sheet + wb_eof + sheet_stream)])
    with open(out_path, "wb") as f:
        f.write(xls_bytes)


def write_ppt(out_path: str) -> None:
    def rec_hdr(ver: int, inst: int, rtype: int, length: int) -> bytes:
        return struct.pack("<HHI", (ver & 0xF) | ((inst & 0xFFF) << 4), rtype, length)

    def atom(ver: int, inst: int, rtype: int, payload: bytes) -> bytes:
        return rec_hdr(ver, inst, rtype, len(payload)) + payload

    def container(inst: int, rtype: int, children: bytes) -> bytes:
        return rec_hdr(0xF, inst, rtype, len(children)) + children

    def build_summary_info() -> bytes:
        fmtid = bytes.fromhex("e0859ff2f94f6810ab9108002b27b3d9")
        app_bytes = b"Microsoft PowerPoint\x00"
        prop1 = struct.pack("<II", 2, 1252)
        prop18 = struct.pack("<II", 30, len(app_bytes)) + app_bytes
        while len(prop18) % 4:
            prop18 += b"\x00"
        sec_hdr_len = 8 + 2 * 8
        off1 = sec_hdr_len
        off2 = off1 + len(prop1)
        section = struct.pack("<IIIIII", off2 + len(prop18), 2, 1, off1, 18, off2) + prop1 + prop18
        pset_hdr = struct.pack("<HHI16sI", 0xFFFE, 0, 0x00020105, b"\x00" * 16, 1) + fmtid + struct.pack("<I", 48)
        return pset_hdr + section

    def make_drawing(spid_base: int) -> bytes:
        fdg = atom(0, 1, 0xF008, struct.pack("<II", 1, spid_base))
        fspgr = atom(1, 0, 0xF009, struct.pack("<IIII", 0, 0, 0, 0))
        fsp = atom(2, 0, 0xF00A, struct.pack("<II", spid_base, 0x00000005))
        return container(0, 0x040C, container(0, 0xF002, fdg + container(0, 0xF003, container(0, 0xF004, fspgr + fsp))))

    ppt_clsid = bytes.fromhex("108d81649b4fcf1186ea00aa00b929e8")
    doc_atom = atom(1, 0, 0x03E9, struct.pack("<llllllIIHHBBBB", 5760, 4320, 4320, 5760, 1, 2, 0, 0, 1, 0, 0, 0, 0, 1))
    font_entity = atom(0, 0, 0x0FB7, "Arial".encode("utf-16-le").ljust(64, b"\x00") + b"\x00\x00\x00\x00")
    env_cont = container(0, 0x03F2, container(0, 0x07D5, font_entity) + atom(0, 4, 0x0FA3, struct.pack("<H", 0)))
    master_list = container(1, 0x0FF0, atom(0, 0, 0x03F3, struct.pack("<IIIII", 2, 0, 0, 0x80000000, 0)))
    slide_list = container(0, 0x0FF0, atom(0, 0, 0x03F3, struct.pack("<IIIII", 3, 0, 0, 256, 0)))
    drawing_group = container(0, 0x040B, container(0, 0xF000, atom(0, 0, 0xF006, struct.pack("<IIII", 1026, 2, 2, 1))))
    doc_container = container(0, 0x03E8, doc_atom + env_cont + master_list + slide_list + drawing_group + atom(0, 0, 0x03EA, b""))

    color_scheme = atom(0, 1, 0x07F0, struct.pack("<8I", 0x00FFFFFF, 0x00000000, 0x00808080, 0x00000000, 0x00E3E0BB, 0x00333399, 0x00FF9900, 0x00CC9900))
    main_master = container(0, 0x03F8, atom(2, 0, 0x03F9, struct.pack("<I8sIIHH", 0, b"\x00" * 8, 0, 0, 7, 0)) + make_drawing(1024) + color_scheme)
    slide1 = container(0, 0x03EE, atom(2, 0, 0x03EF, struct.pack("<I8sIIHH", 12, b"\x00" * 8, 0x80000000, 0, 7, 0)) + make_drawing(2048) + color_scheme)

    off_p1 = 0
    off_p2 = len(doc_container)
    off_p3 = off_p2 + len(main_master)
    off_persist_dir = off_p3 + len(slide1)
    persist_dir = atom(0, 0, 0x1772, struct.pack("<I3I", (3 << 20) | 1, off_p1, off_p2, off_p3))
    off_user_edit = off_persist_dir + len(persist_dir)
    user_edit = atom(0, 0, 0x0FF5, struct.pack("<IHBBIIIIHH", 256, 0x03F4, 0, 3, 0, off_persist_dir, 1, 4, 1, 0))
    ppt_doc_stream = doc_container + main_master + slide1 + persist_dir + user_edit

    ansi_user = b"User"
    uni_user = "User".encode("utf-16-le")
    cu_payload = struct.pack("<IIIHHBBH", 20, 0xE391C05F, off_user_edit, len(ansi_user), 0x03F4, 3, 0, 0) + ansi_user + struct.pack("<I", 8) + uni_user
    current_user_stream = atom(0, 0, 0x0FF6, cu_payload)

    ppt_bytes = build_ole2(
        [
            ("Current User", current_user_stream),
            ("PowerPoint Document", ppt_doc_stream),
            ("\x05SummaryInformation", build_summary_info()),
        ],
        root_clsid=ppt_clsid,
    )
    with open(out_path, "wb") as f:
        f.write(ppt_bytes)


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: gen_templates.py <output_dir>", file=sys.stderr)
        return 1
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    write_textutil_template("docx", os.path.join(out_dir, "blank.docx"))
    write_textutil_template("doc", os.path.join(out_dir, "blank.doc"))
    write_textutil_template("rtf", os.path.join(out_dir, "blank.rtf"))
    write_xlsx(os.path.join(out_dir, "blank.xlsx"))
    write_xls(os.path.join(out_dir, "blank.xls"))
    write_pptx(os.path.join(out_dir, "blank.pptx"))
    write_ppt(os.path.join(out_dir, "blank.ppt"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
