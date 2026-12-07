/*
 * SPDX-FileCopyrightText: 2026 The P4 Language Consortium
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <core.p4>
#include <v1model.p4>

header ethernet_t {
    bit<48> dst_addr;
    bit<48> src_addr;
    bit<16> ether_type;
}

header opt_t {
    bit<16> f1;
    bit<16> f2;
}

struct headers_t {
    ethernet_t eth;
    opt_t opt;
}

struct metadata_t {
    bit<32> hash_val;
}

parser MyParser(packet_in pkt, out headers_t hdr, inout metadata_t meta,
                inout standard_metadata_t std) {
    state start {
        pkt.extract(hdr.eth);
        transition select(hdr.eth.ether_type) {
            0x1234: parse_opt;
            default: accept;
        }
    }
    state parse_opt {
        pkt.extract(hdr.opt);
        transition accept;
    }
}

control MyVerifyChecksum(inout headers_t hdr, inout metadata_t meta) {
    apply {}
}

control MyIngress(inout headers_t hdr, inout metadata_t meta,
                  inout standard_metadata_t std) {
    action drop() {
        mark_to_drop(std);
    }

    action fwd(bit<9> port) {
        std.egress_spec = port;
    }

    table check_hash {
        key = {
            meta.hash_val: exact;
        }
        actions = {
            drop;
            fwd;
        }
        default_action = fwd(1);
    }

    apply {
        // When hdr.opt is invalid (ether_type != 0x1234), hdr.opt.f1 is tainted.
        // hash() must propagate taint to meta.hash_val rather than setting it to untainted 0.
        hash(meta.hash_val, HashAlgorithm.crc16, (bit<32>)0,
             {hdr.eth.ether_type, hdr.opt.f1}, (bit<32>)2048);
        check_hash.apply();
    }
}

control MyEgress(inout headers_t hdr, inout metadata_t meta,
                 inout standard_metadata_t std) {
    apply {}
}

control MyComputeChecksum(inout headers_t hdr, inout metadata_t meta) {
    apply {}
}

control MyDeparser(packet_out pkt, in headers_t hdr) {
    apply {
        pkt.emit(hdr.eth);
        pkt.emit(hdr.opt);
    }
}

V1Switch(MyParser(), MyVerifyChecksum(), MyIngress(), MyEgress(),
         MyComputeChecksum(), MyDeparser()) main;
