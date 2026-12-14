package com.voidstates.ledger;

import android.app.Activity;
import android.content.Intent;
import android.content.IntentSender;

import com.google.android.gms.auth.api.identity.AuthorizationRequest;
import com.google.android.gms.auth.api.identity.AuthorizationResult;
import com.google.android.gms.auth.api.identity.Identity;
import com.google.android.gms.common.GoogleApiAvailability;
import com.google.android.gms.common.api.ApiException;
import com.google.android.gms.common.api.Scope;

import org.qtproject.qt.android.bindings.QtActivity;

import java.util.Arrays;

public class LedgerActivity extends QtActivity {
    private static final int GOOGLE_AUTHORIZATION = 7123;
    private int pendingAuthorization;

    private static native void googleAuthorizationFinished(int request, String accessToken);

    public void authorizeLedgerDrive(int request, boolean interactive) {
        runOnUiThread(() -> {
            if (GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(this) != 0) {
                googleAuthorizationFinished(request, "");
                return;
            }
            AuthorizationRequest authorization = AuthorizationRequest.builder()
                .setRequestedScopes(Arrays.asList(
                    new Scope("https://www.googleapis.com/auth/drive.appdata"),
                    new Scope("openid"),
                    new Scope("https://www.googleapis.com/auth/userinfo.email")))
                .build();

            Identity.getAuthorizationClient(this).authorize(authorization)
                .addOnSuccessListener(result -> {
                    if (!result.hasResolution()) {
                        complete(request, result);
                    } else if (interactive && result.getPendingIntent() != null) {
                        try {
                            pendingAuthorization = request;
                            startIntentSenderForResult(result.getPendingIntent().getIntentSender(),
                                GOOGLE_AUTHORIZATION, null, 0, 0, 0);
                        } catch (IntentSender.SendIntentException error) {
                            pendingAuthorization = 0;
                            googleAuthorizationFinished(request, "");
                        }
                    } else {
                        googleAuthorizationFinished(request, "");
                    }
                })
                .addOnFailureListener(error -> googleAuthorizationFinished(request, ""));
        });
    }

    @Override
    public void onActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != GOOGLE_AUTHORIZATION) {
            super.onActivityResult(requestCode, resultCode, data);
            return;
        }
        int request = pendingAuthorization;
        pendingAuthorization = 0;
        if (request == 0)
            return;
        if (resultCode != Activity.RESULT_OK || data == null) {
            googleAuthorizationFinished(request, "");
            return;
        }
        try {
            complete(request, Identity.getAuthorizationClient(this).getAuthorizationResultFromIntent(data));
        } catch (ApiException error) {
            googleAuthorizationFinished(request, "");
        }
    }

    private static void complete(int request, AuthorizationResult result) {
        String token = result.getAccessToken();
        googleAuthorizationFinished(request, token != null ? token : "");
    }
}
