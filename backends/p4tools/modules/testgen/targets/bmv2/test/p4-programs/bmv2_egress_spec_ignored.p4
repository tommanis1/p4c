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

struct headers_t {
    ethernet_t eth;
}

struct metadata_t {}

parser MyParser(packet_in pkt, out headers_t hdr, inout metadata_t meta,
                inout standard_metadata_t std) {
    state start {
        pkt.extract(hdr.eth);
        transition accept;
    }
}

control MyVerifyChecksum(inout headers_t hdr, inout metadata_t meta) {
    apply {}
}

control MyIngress(inout headers_t hdr, inout metadata_t meta,
                  inout standard_metadata_t std) {
    apply {
        if (hdr.eth.ether_type == 0x0800) {
            std.egress_spec = 1;
        } else if (hdr.eth.ether_type == 0x0806) {
            mark_to_drop(std);
        } else {
            std.egress_spec = 3;
        }
    }
}

control MyEgress(inout headers_t hdr, inout metadata_t meta,
                 inout standard_metadata_t std) {
    apply {
        // Writing a non-drop port to egress_spec in egress neither reroutes a forwarded
        // packet (0x0800 must still exit on port 1) nor resurrects a packet dropped in
        // ingress (0x0806 must remain dropped). Calling mark_to_drop() in egress still drops.
        if (hdr.eth.ether_type == 0x0800) {
            std.egress_spec = 2;
        } else if (hdr.eth.ether_type == 0x0806) {
            std.egress_spec = 4;
        } else {
            mark_to_drop(std);
        }
    }
}

control MyComputeChecksum(inout headers_t hdr, inout metadata_t meta) {
    apply {}
}

control MyDeparser(packet_out pkt, in headers_t hdr) {
    apply {
        pkt.emit(hdr.eth);
    }
}

V1Switch(MyParser(), MyVerifyChecksum(), MyIngress(), MyEgress(),
         MyComputeChecksum(), MyDeparser()) main;
