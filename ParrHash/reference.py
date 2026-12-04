"""Independent batch implementation of the specified canonical forest."""
import hashlib, struct, sys
from pathlib import Path
D = b'LAB-7319/PARRHASH/V1\0'
def H(tag, data): return hashlib.sha256(D + tag + data).digest()
def digest(data):
    leaves = [H(b'L', struct.pack('>QI', i//4096, len(data[i:i+4096])) + data[i:i+4096]) for i in range(0,len(data),4096)]
    def subtree(nodes, level):
        if level == 0: return nodes[0]
        half = len(nodes)//2
        return H(b'N', struct.pack('>I',level-1)+subtree(nodes[:half],level-1)+subtree(nodes[half:],level-1))
    forest=[]; offset=0
    for level in reversed(range(len(leaves).bit_length())):
        if len(leaves) & (1<<level):
            forest.append(struct.pack('>I',level)+subtree(leaves[offset:offset+(1<<level)],level))
            offset += 1<<level
    return H(b'R',struct.pack('>QQI',len(data),len(leaves),len(forest))+b''.join(forest)).hex()
if __name__ == '__main__':
    print(digest(Path(sys.argv[1]).read_bytes()))
