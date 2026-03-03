package c.a.a.e;

import java.text.SimpleDateFormat;
import java.util.UUID;

/* JADX INFO: renamed from: c.a.a.e.b */
/* JADX INFO: loaded from: classes.dex */
public class BleUuids {

    /* JADX INFO: renamed from: a */
    public static final SimpleDateFormat TIME_FORMAT_24H = new SimpleDateFormat("HH:mm");

    /* JADX INFO: renamed from: b */
    public static final UUID SERVICE_BBQ;

    /* JADX INFO: renamed from: c */
    public static final UUID CHAR_AUTH_RESPONSE;

    /* JADX INFO: renamed from: d */
    public static final UUID CHAR_PAIRING_WRITE;

    /* JADX INFO: renamed from: e */
    public static final UUID CHAR_TEMPERATURE_DATA;

    /* JADX INFO: renamed from: f */
    public static final UUID CHAR_COMMAND_WRITE;

    /* JADX INFO: renamed from: g */
    public static final UUID SERVICE_DEVICE_INFO;

    /* JADX INFO: renamed from: h */
    public static final UUID CHAR_FIRMWARE_VERSION;

    static {
        new SimpleDateFormat("hh:mm a");
        SERVICE_BBQ = UUID.fromString("0000fff0-0000-1000-8000-00805f9b34fb");
        CHAR_AUTH_RESPONSE = UUID.fromString("0000fff1-0000-1000-8000-00805f9b34fb");
        CHAR_PAIRING_WRITE = UUID.fromString("0000fff2-0000-1000-8000-00805f9b34fb");
        CHAR_TEMPERATURE_DATA = UUID.fromString("0000fff4-0000-1000-8000-00805f9b34fb");
        CHAR_COMMAND_WRITE = UUID.fromString("0000fff5-0000-1000-8000-00805f9b34fb");
        SERVICE_DEVICE_INFO = UUID.fromString("0000180a-0000-1000-8000-00805f9b34fb");
        CHAR_FIRMWARE_VERSION = UUID.fromString("00002A26-0000-1000-8000-00805f9b34fb");
    }
}
