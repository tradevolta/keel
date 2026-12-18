--  SPDX-License-Identifier: Apache-2.0
--  Test only: the mbedTLS TLS server on stack B, fed with ciphertext
--  bytes received on B's TCP socket.
with Keel.Net; use Keel.Net;

package TLS_Server is
   function Init (Cert_Path, Key_Path : String) return Integer;
   function Feed (Data : Byte_Array) return Integer;
   procedure Take (Data : out Byte_Array; Len : out Natural);
   --  0 done, 1 want more I/O, negative error
   function Handshake return Integer;
   --  plaintext bytes read (> 0), 0 if none yet, negative on error
   function Read (Data : out Byte_Array) return Integer;
   function Write (Data : Byte_Array) return Integer;
end TLS_Server;
