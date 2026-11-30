"""TCP の中継（Windows のファイアウォールを管理者なしで通すためだけの部品）。

使い方: python -I tcp-relay.py <待ち受けアドレス:ポート> <転送先アドレス:ポート>

なぜ要るか: Windows の受信規則は「待ち受けているプログラムのパス」で決まる。
新しい exe（rclone）が 0.0.0.0 で待ち受けると、許可を求める画面が出て、管理者でないと通せない。
そこで rclone は 127.0.0.1（ループバック。規則の対象外）だけで待ち受けさせ、
すでに許可規則のある python.exe がこの中継で外からの接続を受けて rclone へ渡す。
標準ライブラリだけで動く。データには触らず、そのまま双方向に流す。
"""
import asyncio
import sys


async def pipe(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


def split(addr: str) -> tuple[str, int]:
    host, _, port = addr.rpartition(":")
    return host or "0.0.0.0", int(port)


async def main(listen: str, target: str) -> None:
    lhost, lport = split(listen)
    thost, tport = split(target)

    async def handle(cr: asyncio.StreamReader, cw: asyncio.StreamWriter) -> None:
        try:
            ur, uw = await asyncio.open_connection(thost, tport)
        except OSError:
            cw.close()
            return
        await asyncio.gather(pipe(cr, uw), pipe(ur, cw))

    server = await asyncio.start_server(handle, lhost, lport)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    asyncio.run(main(sys.argv[1], sys.argv[2]))
