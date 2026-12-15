package com.mkolonias.snooker;

import android.app.Activity;
import android.content.Intent;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

public final class TableBridge extends GodotPlugin {
    private static final String PLAYER="com.unity3d.player.UnityPlayerActivity";
    private static final String KEY="snooker.ticket";
    private static final int REQUEST=0x5354;
    private String active,response;
    private File packet;

    public TableBridge(Godot engine){super(engine);}
    @Override public String getPluginName(){return "TableBridge";}
    private boolean valid(String id){return id!=null && id.matches("[0-9a-f]{32}");}
    @UsedByGodot public synchronized String saved(String ticket) {
        Activity a=getActivity();
        if (a==null || !valid(ticket))return "";
        File file=new File(a.getFilesDir(),"tables/"+ticket+".json");
        if(!file.isFile() || file.length()>900000)return "";
        try{return new String(Files.readAllBytes(file.toPath()),StandardCharsets.UTF_8);}
        catch(IOException e){return "";}
    }
    @UsedByGodot public synchronized void retire(String ticket) {
        Activity a=getActivity();
        if(a!=null && valid(ticket) && !ticket.equals(active))
            new File(a.getFilesDir(),"tables/"+ticket+".json").delete();
    }
    @UsedByGodot public synchronized boolean launch(String ticket,String json) {
        Activity a=getActivity();
        if(a==null || active!=null || !valid(ticket) || json==null || json.length()>800000)return false;
        Intent intent=new Intent().setClassName(a,PLAYER).putExtra(KEY,ticket);
        if(intent.resolveActivity(a.getPackageManager())==null)return false;
        File dir=new File(a.getCacheDir(),"snooker");
        if(!dir.isDirectory()&&!dir.mkdirs())return false;
        packet=new File(dir,ticket+".json");
        try(FileOutputStream s=new FileOutputStream(packet)){s.write(json.getBytes(StandardCharsets.UTF_8));}
        catch(IOException e){clear();return false;}
        active=ticket;response="waiting";
        a.runOnUiThread(()->{
            synchronized(TableBridge.this){
                if(!ticket.equals(active))return;
                try{a.startActivityForResult(intent,REQUEST);}
                catch(RuntimeException e){response="classic";}
            }
        });
        return true;
    }
    @Override public synchronized void onMainActivityResult(int requestCode,int resultCode,Intent data) {
        if(requestCode!=REQUEST || active==null || !"waiting".equals(response))return;
        String token=data==null?null:data.getStringExtra(KEY);
        if(token==null || !active.equals(token))response="interrupted";
        else response=resultCode==Activity.RESULT_OK?"returned":"classic";
    }
    @UsedByGodot public synchronized String status(String ticket) {
        if(active==null || !active.equals(ticket))return "interrupted";
        String s=response;
        if(!"waiting".equals(s))clear();
        return s;
    }
    private void clear(){if(packet!=null)packet.delete();packet=null;active=response=null;}
}
