using System;

namespace LanTrans {
    internal static class ConversationRenderState {
        internal static void Update(ref string completedSignature, string signature, Action render) {
            if (completedSignature != null && completedSignature == signature) return;
            // The panel may be changed even if rendering throws. Its old key
            // must not suppress a retry, including a return to older content.
            completedSignature = null;
            render();
            completedSignature = signature;
        }
    }
}
