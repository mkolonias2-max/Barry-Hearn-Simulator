package com.mkolonias.snooker;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import org.json.JSONObject;

// This activity is substituted only for the CI emulator round trip.
public final class ReplayProbe extends Activity {
    private static final String KEY="snooker.ticket";
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String id=getIntent().getStringExtra(KEY);
        try {
            if(id==null||!id.matches("[0-9a-f]{32}"))throw new AssertionError("Invalid id");
            File packet=new File(getCacheDir(),"snooker/"+id+".json");
            JSONObject fixture=new JSONObject(new String(Files.readAllBytes(packet.toPath()),StandardCharsets.UTF_8));
            if(fixture.getJSONArray("players").length()!=2||fixture.has("cash"))throw new AssertionError("Invalid packet");
            int n=getPreferences(MODE_PRIVATE).getInt("step",0);
            getPreferences(MODE_PRIVATE).edit().putInt("step",n+1).commit();
            File dir=new File(getFilesDir(),"tables");
            if(!dir.isDirectory()&&!dir.mkdirs())throw new AssertionError("Failed to make tables");
            Files.write(new File(dir,id+".json").toPath(),fixture.toString().getBytes(StandardCharsets.UTF_8));
            Intent reply=new Intent().putExtra(KEY,n==2?"outdated":id);
            setResult(n==1?RESULT_FIRST_USER:RESULT_OK,reply);
            finish();
        }catch(Exception e){throw new AssertionError(e);}
    }
}
