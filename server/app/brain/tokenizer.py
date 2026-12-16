"""Small UTF-8 byte tokenizer; no downloaded vocabulary or model assets."""


class ByteTokenizer:
    PAD_ID = 0
    BOS_ID = 1
    EOS_ID = 2
    BYTE_OFFSET = 3
    VOCAB_SIZE = 259

    def encode(self, text: str, *, add_bos: bool = False, add_eos: bool = False) -> list[int]:
        token_ids = [byte + self.BYTE_OFFSET for byte in text.encode("utf-8")]
        if add_bos:
            token_ids.insert(0, self.BOS_ID)
        if add_eos:
            token_ids.append(self.EOS_ID)
        return token_ids

    def decode(self, token_ids: list[int], *, skip_special: bool = True) -> str:
        payload = bytearray()
        for token_id in token_ids:
            value = int(token_id)
            if self.BYTE_OFFSET <= value < self.VOCAB_SIZE:
                payload.append(value - self.BYTE_OFFSET)
            elif not skip_special and value in (self.PAD_ID, self.BOS_ID, self.EOS_ID):
                payload.extend(f"<{value}>".encode("ascii"))
        return payload.decode("utf-8", errors="replace")
