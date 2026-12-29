// The two file formats an Apple Wallet pass needs: a detached PKCS#7 signature and a zip.
import { createHash, createSign, X509Certificate } from "node:crypto";

// ---- DER (the binary format of certificates and signatures) ----
function der(tag: number, ...parts: Buffer[]) {
  const body = Buffer.concat(parts);
  let n = body.length;
  if (n < 128) return Buffer.concat([Buffer.from([tag, n]), body]);
  const len: number[] = [];
  for (; n; n = Math.floor(n / 256)) len.unshift(n % 256);
  return Buffer.concat([Buffer.from([tag, 0x80 | len.length, ...len]), body]);
}
function read(buf: Buffer, at: number) {
  let len = buf[at + 1], start = at + 2;
  if (len & 0x80) {
    const n = len & 0x7f;
    len = buf.readUIntBE(start, n);
    start += n;
  }
  return { tag: buf[at], start, end: start + len, all: buf.subarray(at, start + len) };
}
const oid = (hex: string) => der(0x06, Buffer.from(hex, "hex"));
const seq = (...p: Buffer[]) => der(0x30, ...p);
// DER wants the members of a set in byte order.
const set = (...p: Buffer[]) => der(0x31, ...p.sort(Buffer.compare));
const octets = (b: Buffer) => der(0x04, b);
const one = der(0x02, Buffer.from([1]));
const PKCS7 = "2a864886f70d0107", PKCS9 = "2a864886f70d0109";
const sha256 = seq(oid("608648016503040201"), der(0x05));
const rsa = seq(oid("2a864886f70d010101"), der(0x05));

// Who issued the certificate and its serial number, copied byte for byte.
function issuerAndSerial(cert: Buffer) {
  const tbs = read(cert, read(cert, 0).start);
  let part = read(cert, tbs.start);
  if (part.tag === 0xa0) part = read(cert, part.end);
  const serial = part;
  const algorithm = read(cert, serial.end);
  return seq(read(cert, algorithm.end).all, serial.all);
}

export function sign(data: Buffer, certPem: string, keyPem: string, chainPem: string, now = new Date()) {
  const cert = new X509Certificate(certPem).raw;
  const certs = [cert, ...(chainPem ? [new X509Certificate(chainPem).raw] : [])];
  const time = now.toISOString().replace(/[-:T]/g, "").slice(2, 14) + "Z";
  const attribute = (type: string, value: Buffer) => seq(oid(PKCS9 + type), set(value));
  const signed = set(
    attribute("03", oid(PKCS7 + "01")),
    attribute("05", der(0x17, Buffer.from(time))),
    attribute("04", octets(createHash("sha256").update(data).digest())),
  );
  const signature = createSign("RSA-SHA256").update(signed).sign(keyPem);
  // Inside the signer the same attributes carry another tag.
  const attributes = Buffer.from(signed);
  attributes[0] = 0xa0;
  const signer = seq(one, issuerAndSerial(cert), sha256, attributes, rsa, octets(signature));
  return seq(oid(PKCS7 + "02"), der(0xa0, seq(one, set(sha256), seq(oid(PKCS7 + "01")), der(0xa0, ...certs), set(signer))));
}

// ---- zip, without compression ----
const TABLE = Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});
const crc32 = (b: Buffer) => {
  let c = 0xffffffff;
  for (const x of b) c = TABLE[(c ^ x) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
};

export function zip(files: Record<string, Buffer>) {
  const locals: Buffer[] = [], central: Buffer[] = [];
  let offset = 0;
  for (const [name, data] of Object.entries(files)) {
    const n = Buffer.from(name), crc = crc32(data);
    const common = Buffer.alloc(26);
    common.writeUInt16LE(20, 0);
    common.writeUInt16LE(0x21, 8); // date: 1 January 1980
    common.writeUInt32LE(crc, 10);
    common.writeUInt32LE(data.length, 14);
    common.writeUInt32LE(data.length, 18);
    common.writeUInt16LE(n.length, 22);
    const local = Buffer.concat([Buffer.from("504b0304", "hex"), common, n, data]);
    const tail = Buffer.alloc(14);
    tail.writeUInt32LE(offset, 10);
    central.push(Buffer.concat([Buffer.from("504b01021400", "hex"), common, tail, n]));
    locals.push(local);
    offset += local.length;
  }
  const directory = Buffer.concat(central);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(central.length, 8);
  end.writeUInt16LE(central.length, 10);
  end.writeUInt32LE(directory.length, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...locals, directory, end]);
}
