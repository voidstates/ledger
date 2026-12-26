package com.voidstates.ledger.bento;

import android.content.Intent;
import com.google.zxing.integration.android.IntentIntegrator;
import com.google.zxing.integration.android.IntentResult;
import org.qtproject.qt.android.bindings.QtActivity;

public class LedgerActivity extends QtActivity {
    private static native void onPairingScan(String contents);

    public void startPairingScan(final String prompt) {
        runOnUiThread(() -> new IntentIntegrator(this)
            .setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
            .setPrompt(prompt)
            .setBeepEnabled(false)
            .setBarcodeImageEnabled(false)
            .setOrientationLocked(false)
            .initiateScan());
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        IntentResult result = IntentIntegrator.parseActivityResult(requestCode, resultCode, data);
        if (result != null) {
            onPairingScan(result.getContents());
        } else {
            super.onActivityResult(requestCode, resultCode, data);
        }
    }
}
