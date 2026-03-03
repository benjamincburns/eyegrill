package com.example.bbqtemperature.service;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.graphics.BitmapFactory;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Message;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import butterknife.R;
import c.a.a.b.BbqPresetRepository;
import c.a.a.d.ProbeAlarmManager;
import c.a.a.d.TemperatureRecorder;
import c.a.a.e.AppUtils;
import c.a.a.e.BleUuids;
import com.example.bbqtemperature.activity.BbqMainActivity;
import java.io.UnsupportedEncodingException;
import java.util.ArrayList;
import java.util.List;
import java.util.Queue;
import java.util.Timer;
import java.util.TimerTask;
import java.util.UUID;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/* JADX INFO: loaded from: classes.dex */
public class MyBbqBleService extends Service {

    /* JADX INFO: renamed from: A */
    private BluetoothGattCharacteristic authResponseChar;

    /* JADX INFO: renamed from: B */
    private BluetoothGattCharacteristic pairingWriteChar;

    /* JADX INFO: renamed from: C */
    private BluetoothGattCharacteristic temperatureDataChar;

    /* JADX INFO: renamed from: D */
    private BluetoothGattCharacteristic commandWriteChar;

    /* JADX INFO: renamed from: E */
    private BluetoothGattService deviceInfoService;

    /* JADX INFO: renamed from: F */
    private BluetoothGattCharacteristic firmwareVersionChar;

    /* JADX INFO: renamed from: J */
    private BbqThermometer thermometerModel;

    /* JADX INFO: renamed from: K */
    private IntentReceiver intentReceiver;

    /* JADX INFO: renamed from: M */
    private int storedPairingKey;

    /* JADX INFO: renamed from: O */
    private int reconnectAttempts;

    /* JADX INFO: renamed from: S */
    private SharedPreferences sharedPrefs;

    /* JADX INFO: renamed from: T */
    private SharedPreferences.Editor prefsEditor;

    /* JADX INFO: renamed from: Z */
    private DisconnectTimeoutRunnable disconnectTimeoutRunnable;

    /* JADX INFO: renamed from: b */
    private Timer scanRetryTimer;

    /* JADX INFO: renamed from: c */
    private ProbeAlarmManager alarmManager;

    /* JADX INFO: renamed from: d */
    private TemperatureRecorder temperatureRecorder;

    /* JADX INFO: renamed from: v */
    private BluetoothManager bluetoothManager;

    /* JADX INFO: renamed from: w */
    private BluetoothAdapter bluetoothAdapter;

    /* JADX INFO: renamed from: x */
    private String targetDeviceAddress;

    /* JADX INFO: renamed from: y */
    private BluetoothGatt bluetoothGatt;

    /* JADX INFO: renamed from: z */
    private BluetoothGattService mainBbqService;

    /* JADX INFO: renamed from: a */
    private String TAG = MyBbqBleService.class.getSimpleName();

    /* JADX INFO: renamed from: e */
    private final byte[] CMD_MANUAL_PAIR = {32, 7, 6, 5, 4, 3, 2, 1, 1, 1, 1, 1, 0, 0, 0};

    /* JADX INFO: renamed from: f */
    private final byte[] CMD_AUTO_PAIR = {33, 7, 6, 5, 4, 3, 2, 1, -72, 34, 0, 0, 0, 0, 0};

    /* JADX INFO: renamed from: g */
    private final byte[] CMD_READ_BATTERY = {8, 36, 0, 0, 0, 0};

    /* JADX INFO: renamed from: h */
    private final byte[] CMD_READ_FW_VERSION = {8, 35, 0, 0, 0, 0};

    /* JADX INFO: renamed from: i */
    private final byte[] CMD_SILENCE = {18, 3, 0, 0, 0, 0};

    /* JADX INFO: renamed from: j */
    private final byte[] CMD_SET_FAHRENHEIT = {2, 1, 0, 0, 0, 0};

    /* JADX INFO: renamed from: k */
    private final byte[] CMD_SET_CELSIUS = {2, 0, 0, 0, 0, 0};

    /* JADX INFO: renamed from: l */
    private final byte[] CMD_ALARM_ENABLE = {-3, 1, 1, 1, 0, 0};

    /* JADX INFO: renamed from: m */
    private final byte[] CMD_ALARM_DISABLE = {-3, 1, 0, 1, 0, 0};

    /* JADX INFO: renamed from: n */
    private final byte[] CMD_ENABLE_REALTIME_TEMP = {11, 1, 0, 0, 0, 0};

    /* JADX INFO: renamed from: o */
    private final byte[] CMD_FACTORY_RESET = {4, -1, 0, 0, 0, 0};

    /* JADX INFO: renamed from: p */
    private final String[] PROBE_TEMP_INTENTS = {"com.example.bbqtemperature.SERVICE_CH0", "com.example.bbqtemperature.SERVICE_CH1", "com.example.bbqtemperature.SERVICE_CH2", "com.example.bbqtemperature.SERVICE_CH3", "com.example.bbqtemperature.SERVICE_CH4", "com.example.bbqtemperature.SERVICE_CH5"};

    /* JADX INFO: renamed from: q */
    private final String[] PROBE_NODATA_INTENTS = {"com.example.bbqtemperature.CH0_NODATA", "com.example.bbqtemperature.CH1_NODATA", "com.example.bbqtemperature.CH2_NODATA", "com.example.bbqtemperature.CH3_NODATA", "com.example.bbqtemperature.CH4_NODATA", "com.example.bbqtemperature.CH5_NODATA"};

    /* JADX INFO: renamed from: r */
    private int MAX_VALID_TEMP = 300;

    /* JADX INFO: renamed from: s */
    private int minValidTemp = 1;

    /* JADX INFO: renamed from: t */
    private int firmwareMajor = 1;

    /* JADX INFO: renamed from: u */
    private int firmwareMinor = 0;

    /* JADX INFO: renamed from: G */
    private boolean needsProbeCountDetection = true;

    /* JADX INFO: renamed from: H */
    private int disconnectTimeoutMs = 30000;

    /* JADX INFO: renamed from: I */
    private boolean isExactMatch = true;

    /* JADX INFO: renamed from: L */
    private boolean isBluetoothEnabled = true;

    /* JADX INFO: renamed from: N */
    private int storedProbeCount = -1;

    /* JADX INFO: renamed from: P */
    private int notifyEnableCount = 0;

    /* JADX INFO: renamed from: Q */
    private Queue<Runnable> commandQueue = new ArrayBlockingQueue(20);

    /* JADX INFO: renamed from: R */
    private List<Integer> rssiHistory = new ArrayList();

    /* JADX INFO: renamed from: U */
    private ExecutorService commandExecutor = Executors.newSingleThreadScheduledExecutor();

    /* JADX INFO: renamed from: V */
    private Handler mainHandler = new MainHandler();

    /* JADX INFO: renamed from: W */
    private BluetoothGattCallback gattCallback = new GattCallback();

    /* JADX INFO: renamed from: X */
    private BluetoothAdapter.LeScanCallback scanCallback = new ScanCallback();

    /* JADX INFO: renamed from: Y */
    private Runnable batteryPollRunnable = new BatteryPollRunnable();

    /* JADX INFO: renamed from: a0 */
    private int scanRetryCount = 0;

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$a */
    class SetUnitRunnable implements Runnable {
        SetUnitRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendSetUnitCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$b */
    class SetDeviceAlarmRunnable implements Runnable {
        SetDeviceAlarmRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendSetAlarmCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$c */
    class SetCoolingTimeRunnable implements Runnable {
        SetCoolingTimeRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendSetCoolingTimeCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$d */
    class SendSilenceCommandRunnable implements Runnable {
        SendSilenceCommandRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendSilenceCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$e */
    class ManualPairRunnable implements Runnable {
        ManualPairRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendManualPairCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$f */
    class AutoPairRunnable implements Runnable {
        AutoPairRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendAutoPairCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$g */
    class BatteryPollRunnable implements Runnable {

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$g$a */
        class ReadBatteryRunnable implements Runnable {
            ReadBatteryRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendReadBatteryCommand();
            }
        }

        BatteryPollRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            if (MyBbqBleService.this.bluetoothGatt == null || MyBbqBleService.this.commandWriteChar == null || !MyBbqBleService.this.isBluetoothEnabled || !MyBbqBleService.this.thermometerModel.isConnected()) {
                return;
            }
            try {
                MyBbqBleService.this.commandQueue.add(new ReadBatteryRunnable());
            } catch (Exception e) {
                e.printStackTrace();
            }
            if (MyBbqBleService.this.commandQueue.size() == 1) {
                MyBbqBleService.this.sendReadBatteryCommand();
            }
            MyBbqBleService.this.mainHandler.postDelayed(this, 300000L);
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$h */
    class MainHandler extends Handler {
        MainHandler() {
        }

        @Override // android.os.Handler
        public void handleMessage(Message message) {
            int i = message.what;
            if (i == 20) {
                MyBbqBleService.this.onConnectedInit();
            } else if (i == 22) {
                MyBbqBleService.this.bluetoothAdapter.startLeScan(MyBbqBleService.this.scanCallback);
            } else {
                if (i != 24) {
                    return;
                }
                MyBbqBleService.this.connectByAddress();
            }
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$i */
    class GattCallback extends BluetoothGattCallback {

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$i$a */
        class ReconnectRunnable implements Runnable {
            ReconnectRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.connectByAddress();
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$i$b */
        class AutoPairOnReconnectRunnable implements Runnable {
            AutoPairOnReconnectRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendAutoPairCommand();
            }
        }

        GattCallback() {
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onCharacteristicChanged(BluetoothGatt bluetoothGatt, BluetoothGattCharacteristic bluetoothGattCharacteristic) {
            byte[] value = bluetoothGattCharacteristic.getValue();
            String str = bluetoothGattCharacteristic.getUuid() + ":";
            for (byte b2 : value) {
                str = str + Integer.toHexString(b2) + ", ";
            }
            if (!bluetoothGattCharacteristic.getUuid().equals(MyBbqBleService.this.authResponseChar.getUuid())) {
                if (bluetoothGattCharacteristic.getUuid().equals(MyBbqBleService.this.temperatureDataChar.getUuid())) {
                    byte[] value2 = bluetoothGattCharacteristic.getValue();
                    if (MyBbqBleService.this.needsProbeCountDetection) {
                        MyBbqBleService.this.prefsEditor.putInt("PROBE_COUNT", value2.length / 2);
                        MyBbqBleService.this.prefsEditor.commit();
                        MyBbqBleService.this.needsProbeCountDetection = false;
                        MyBbqBleService.this.sendBroadcast(new Intent("INTENT_GET_TEMP"));
                    }
                    for (int i = 0; i < value2.length; i += 2) {
                        Double.isNaN(MyBbqBleService.readLittleEndianShort(value2, i));
                        short sRound = (short) Math.round(r3 / 10.0d);
                        Log.i(MyBbqBleService.this.TAG, "onCharacteristicChanged: t: " + ((int) sRound));
                        if (sRound < MyBbqBleService.this.minValidTemp || sRound > MyBbqBleService.this.MAX_VALID_TEMP) {
                            MyBbqBleService myBbqBleService = MyBbqBleService.this;
                            myBbqBleService.sendTemperatureBroadcast(myBbqBleService.PROBE_NODATA_INTENTS[i / 2]);
                        } else {
                            MyBbqBleService myBbqBleService2 = MyBbqBleService.this;
                            int i2 = i / 2;
                            myBbqBleService2.sendProbeReadingBroadcast(myBbqBleService2.PROBE_TEMP_INTENTS[i2], sRound);
                            MyBbqBleService.this.temperatureRecorder.recordTemperature(i2 + 1, sRound);
                        }
                    }
                    return;
                }
                return;
            }
            byte[] value3 = bluetoothGattCharacteristic.getValue();
            if (value3[0] == 32) {
                Log.i("value[0]", "0x20   配对密钥");
                MyBbqBleService.this.storedPairingKey = AppUtils.readBigEndianInt(value3, 1);
                MyBbqBleService.this.prefsEditor.putInt("MIYAO", MyBbqBleService.this.storedPairingKey).apply();
                MyBbqBleService.this.commandQueue.add(new AutoPairOnReconnectRunnable());
                if (MyBbqBleService.this.commandQueue.size() == 1) {
                    MyBbqBleService.this.sendAutoPairCommand();
                    return;
                }
                return;
            }
            if (value3[0] == 33) {
                Log.i("TAG", "0x21");
                if (value3[1] != 0) {
                    if (value3[1] == 1) {
                        Log.i(MyBbqBleService.this.TAG, "connect fail");
                        return;
                    } else {
                        Log.i(MyBbqBleService.this.TAG, "what's this");
                        MyBbqBleService.this.sendTemperatureBroadcast("com.example.bbqtemperature.SERVICE_CONNECT_FAILED");
                        return;
                    }
                }
                MyBbqBleService.this.sendBroadcast(new Intent("com.example.bbqtemperature.SERVICE_PAIR_MIYAO"));
                Log.e("value[1]", "0x00");
                if (!MyBbqBleService.this.targetDeviceAddress.equals(MyBbqBleService.this.thermometerModel.getStoredAddress())) {
                    MyBbqBleService.this.thermometerModel.setStoredAddress(MyBbqBleService.this.targetDeviceAddress);
                }
                MyBbqBleService.this.sendTemperatureBroadcast("com.example.bbqtemperature.SERVICE_YANZHENG");
                MyBbqBleService.this.prefsEditor.putInt("MIYAO", AppUtils.readBigEndianInt(new byte[]{-72, 34, 0, 0}, 0));
                MyBbqBleService.this.prefsEditor.commit();
                MyBbqBleService.this.stopDisconnectTimeout();
                MyBbqBleService.this.alarmManager.triggerAlarm(0);
                MyBbqBleService.this.thermometerModel.setConnected(true);
                MyBbqBleService.this.thermometerModel.setIsFirstConnect(false);
                Log.e(MyBbqBleService.this.TAG, "connect success!");
                MyBbqBleService.this.mainHandler.sendEmptyMessageDelayed(20, 1500L);
                MyBbqBleService.this.isExactMatch = true;
                return;
            }
            if (value3[0] == 35) {
                MyBbqBleService.this.firmwareMajor = value3[1];
                MyBbqBleService.this.firmwareMinor = value3[2];
                if (MyBbqBleService.this.firmwareMajor > 3 || (MyBbqBleService.this.firmwareMajor == 3 && MyBbqBleService.this.firmwareMinor >= 2)) {
                    MyBbqBleService.this.minValidTemp = 0;
                } else {
                    MyBbqBleService.this.minValidTemp = 1;
                }
                int unused = MyBbqBleService.this.firmwareMajor;
                MyBbqBleService.this.prefsEditor.putInt("mainVersions", value3[1]);
                MyBbqBleService.this.prefsEditor.putInt("secondVersions", value3[2]);
                MyBbqBleService.this.prefsEditor.commit();
                return;
            }
            if (value3[0] != 36) {
                if (value3[0] != 255 && value3[0] == 4 && value3[1] == -1) {
                    MyBbqBleService.this.alarmManager.cancelAllAlarms();
                    return;
                }
                return;
            }
            short littleEndianShort = MyBbqBleService.readLittleEndianShort(value3, 1);
            short littleEndianShort2 = MyBbqBleService.readLittleEndianShort(value3, 3);
            Log.i(MyBbqBleService.this.TAG, "onCharacteristicChanged: fullBattery: " + ((int) littleEndianShort2));
            if (littleEndianShort2 == 0) {
                littleEndianShort2 = 6550;
            }
            MyBbqBleService.this.prefsEditor.putInt("FULL_DIAN", littleEndianShort2).commit();
            Intent intent = new Intent("com.example.bbqtemperature.SERVICE_DIANYA");
            intent.putExtra("INTENT_DIANYA", littleEndianShort);
            intent.putExtra("INTENT_FULL_DIANYA", littleEndianShort2);
            MyBbqBleService.this.sendBroadcast(intent);
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onCharacteristicRead(BluetoothGatt bluetoothGatt, BluetoothGattCharacteristic bluetoothGattCharacteristic, int status) {
            super.onCharacteristicRead(bluetoothGatt, bluetoothGattCharacteristic, status);
            Log.i(MyBbqBleService.this.TAG, "onCharacteristicRead: " + bluetoothGattCharacteristic.getUuid().toString());
            if (bluetoothGattCharacteristic.getUuid().equals(MyBbqBleService.this.firmwareVersionChar.getUuid())) {
                if (status == 0) {
                    MyBbqBleService.this.commandQueue.remove();
                    try {
                        String str = new String(bluetoothGattCharacteristic.getValue(), "utf-8");
                        String[] strArrSplit = str.split("\\.");
                        int[] iArr = new int[strArrSplit.length];
                        for (int i = 0; i < strArrSplit.length; i++) {
                            iArr[i] = Integer.parseInt(strArrSplit[i]);
                        }
                        if (iArr[0] > 3 || (iArr[0] == 3 && iArr[1] >= 2)) {
                            MyBbqBleService.this.thermometerModel.setSupportsLowTemp(true);
                        } else {
                            MyBbqBleService.this.thermometerModel.setSupportsLowTemp(false);
                        }
                        Log.e(MyBbqBleService.this.TAG, "onCharacteristicRead: " + str);
                    } catch (UnsupportedEncodingException e) {
                        e.printStackTrace();
                    }
                }
                Log.e(MyBbqBleService.this.TAG, "firmware reversion queue size: " + MyBbqBleService.this.commandQueue.size());
                if (MyBbqBleService.this.commandQueue.size() > 0) {
                    MyBbqBleService.this.commandExecutor.submit((Runnable) MyBbqBleService.this.commandQueue.element());
                }
            }
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onCharacteristicWrite(BluetoothGatt bluetoothGatt, BluetoothGattCharacteristic bluetoothGattCharacteristic, int status) {
            Log.e(MyBbqBleService.this.TAG, "characteristic:status: " + status + ">>>UUid: " + bluetoothGattCharacteristic.getUuid());
            if (bluetoothGattCharacteristic.getUuid().equals(MyBbqBleService.this.commandWriteChar.getUuid())) {
                if (status == 0) {
                    MyBbqBleService.this.commandQueue.remove();
                }
                Log.e(MyBbqBleService.this.TAG, "ff5 queue size: " + MyBbqBleService.this.commandQueue.size());
                if (MyBbqBleService.this.commandQueue.size() <= 0) {
                    Log.i(MyBbqBleService.this.TAG, "onReceive: forceconnect false");
                    return;
                }
            } else if (status == 0) {
                MyBbqBleService.this.commandQueue.remove();
                Log.e(MyBbqBleService.this.TAG, "!ff5 queue size: " + MyBbqBleService.this.commandQueue.size());
                return;
            }
            MyBbqBleService.this.commandExecutor.submit((Runnable) MyBbqBleService.this.commandQueue.element());
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onConnectionStateChange(BluetoothGatt bluetoothGatt, int status, int i) {
            Log.e(MyBbqBleService.this.TAG, "status: " + status + ",new status: " + i);
            if (status == 0 && i == 2) {
                Log.e("tag", "has connected");
                MyBbqBleService.this.commandQueue.clear();
                MyBbqBleService.this.reconnectAttempts = 0;
                MyBbqBleService.this.notifyEnableCount = 0;
                if (MyBbqBleService.this.bluetoothGatt != null) {
                    Log.e("TAG", "开始发现服务");
                    bluetoothGatt.discoverServices();
                    return;
                }
                return;
            }
            MyBbqBleService.this.disconnectAndCloseGatt();
            MyBbqBleService.this.mainHandler.removeCallbacks(MyBbqBleService.this.batteryPollRunnable);
            MyBbqBleService.this.commandQueue.clear();
            Intent intent = new Intent("com.example.bbqtemperature.SERVICE_RSSI");
            intent.putExtra("INTENT_RSSI", -100);
            MyBbqBleService.this.sendBroadcast(intent);
            Log.e("TAG", "connected fail");
            if (!MyBbqBleService.this.isBluetoothEnabled) {
                MyBbqBleService.this.thermometerModel.setConnected(false);
                return;
            }
            if (!MyBbqBleService.this.thermometerModel.isDisconnected()) {
                Log.i(MyBbqBleService.this.TAG, "onConnectionStateChange: delayed 30s send connect fail");
                MyBbqBleService.this.startDisconnectTimeout();
            }
            if (!MyBbqBleService.this.sharedPrefs.getBoolean("scan_have_data", false) || AppUtils.isInBackground(MyBbqBleService.this) || MyBbqBleService.this.thermometerModel.isFirstConnect()) {
                Log.i(MyBbqBleService.this.TAG, "onConnectionStateChange: nothavedata or background or isfirstconnect");
                MyBbqBleService.this.thermometerModel.setConnected(false);
                MyBbqBleService.this.mainHandler.post(new ReconnectRunnable());
                return;
            }
            Log.i(MyBbqBleService.this.TAG, "onConnectionStateChange: have data and forground");
            MyBbqBleService.this.startScanWithRetry();
            if (MyBbqBleService.this.thermometerModel.isConnected()) {
                Log.i(MyBbqBleService.this.TAG, "onConnectionStateChange: send broadcast mode action");
                MyBbqBleService.this.sendBroadcast(new Intent("com.example.bbqtemperature.SERVICE_CONNECT_BROADCAST"));
                MyBbqBleService.this.thermometerModel.setReconnecting();
            }
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onDescriptorWrite(BluetoothGatt bluetoothGatt, BluetoothGattDescriptor bluetoothGattDescriptor, int status) {
            Log.e(MyBbqBleService.this.TAG, "onDescriptorWrite: " + status + " >>> UUID: " + bluetoothGattDescriptor.getUuid());
            if (status == 0) {
                MyBbqBleService.this.notifyEnableCount++;
            }
            Log.e(MyBbqBleService.this.TAG, "notifyCount: " + MyBbqBleService.this.notifyEnableCount);
            int i = MyBbqBleService.this.notifyEnableCount;
            if (i == 1) {
                MyBbqBleService.this.startPairingSequence();
            } else {
                if (i != 2) {
                    return;
                }
                MyBbqBleService.this.sendReadFwVersionCommand();
            }
        }

        /* JADX WARN: Removed duplicated region for block: B:12:0x003f A[LOOP:0: B:10:0x0033->B:12:0x003f, LOOP_END] */
        @Override // android.bluetooth.BluetoothGattCallback
        /*
            Code decompiled incorrectly, please refer to instructions dump.
            To view partially-correct code enable 'Show inconsistent code' option in preferences
        */
        public void onReadRemoteRssi(android.bluetooth.BluetoothGatt r2, int r3, int r4) {
            /*
                r1 = this;
                com.example.bbqtemperature.service.MyBbqBleService r2 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r2 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r2)
                int r2 = r2.size()
                r4 = 5
                r0 = 0
                if (r2 != r4) goto L25
                com.example.bbqtemperature.service.MyBbqBleService r2 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r2 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r2)
                r2.remove(r0)
            L17:
                com.example.bbqtemperature.service.MyBbqBleService r2 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r2 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r2)
                java.lang.Integer r3 = java.lang.Integer.valueOf(r3)
                r2.add(r3)
                goto L32
            L25:
                com.example.bbqtemperature.service.MyBbqBleService r2 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r2 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r2)
                int r2 = r2.size()
                if (r2 >= r4) goto L32
                goto L17
            L32:
                r2 = 0
            L33:
                com.example.bbqtemperature.service.MyBbqBleService r3 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r3 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r3)
                int r3 = r3.size()
                if (r0 >= r3) goto L53
                com.example.bbqtemperature.service.MyBbqBleService r3 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r3 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r3)
                java.lang.Object r3 = r3.get(r0)
                java.lang.Integer r3 = (java.lang.Integer) r3
                int r3 = r3.intValue()
                int r2 = r2 + r3
                int r0 = r0 + 1
                goto L33
            L53:
                com.example.bbqtemperature.service.MyBbqBleService r3 = com.example.bbqtemperature.service.MyBbqBleService.this
                java.util.List r3 = com.example.bbqtemperature.service.MyBbqBleService.getRssiHistory(r3)
                int r3 = r3.size()
                int r2 = r2 / r3
                android.content.Intent r3 = new android.content.Intent
                java.lang.String r4 = "com.example.bbqtemperature.SERVICE_RSSI"
                r3.<init>(r4)
                java.lang.String r4 = "INTENT_RSSI"
                r3.putExtra(r4, r2)
                com.example.bbqtemperature.service.MyBbqBleService r2 = com.example.bbqtemperature.service.MyBbqBleService.this
                r2.sendBroadcast(r3)
                return
            */
            throw new UnsupportedOperationException("Method not decompiled: com.example.bbqtemperature.service.MyBbqBleService.GattCallback.onReadRemoteRssi(android.bluetooth.BluetoothGatt, int, int):void");
        }

        @Override // android.bluetooth.BluetoothGattCallback
        public void onServicesDiscovered(BluetoothGatt bluetoothGatt, int i) {
            String str;
            String str2;
            Log.i(MyBbqBleService.this.TAG, "onServicesDiscovered: ");
            if (i == 0) {
                if (bluetoothGatt == null || MyBbqBleService.this.bluetoothGatt == null) {
                    str = MyBbqBleService.this.TAG;
                    str2 = "gatt or mbluetoothgatt is null";
                } else {
                    MyBbqBleService.this.mainBbqService = bluetoothGatt.getService(BleUuids.SERVICE_BBQ);
                    MyBbqBleService.this.deviceInfoService = bluetoothGatt.getService(BleUuids.SERVICE_DEVICE_INFO);
                    MyBbqBleService myBbqBleService = MyBbqBleService.this;
                    myBbqBleService.firmwareVersionChar = myBbqBleService.deviceInfoService.getCharacteristic(BleUuids.CHAR_FIRMWARE_VERSION);
                    if (MyBbqBleService.this.mainBbqService != null) {
                        MyBbqBleService myBbqBleService2 = MyBbqBleService.this;
                        myBbqBleService2.authResponseChar = myBbqBleService2.mainBbqService.getCharacteristic(BleUuids.CHAR_AUTH_RESPONSE);
                        MyBbqBleService myBbqBleService3 = MyBbqBleService.this;
                        myBbqBleService3.pairingWriteChar = myBbqBleService3.mainBbqService.getCharacteristic(BleUuids.CHAR_PAIRING_WRITE);
                        MyBbqBleService myBbqBleService4 = MyBbqBleService.this;
                        myBbqBleService4.temperatureDataChar = myBbqBleService4.mainBbqService.getCharacteristic(BleUuids.CHAR_TEMPERATURE_DATA);
                        MyBbqBleService myBbqBleService5 = MyBbqBleService.this;
                        myBbqBleService5.commandWriteChar = myBbqBleService5.mainBbqService.getCharacteristic(BleUuids.CHAR_COMMAND_WRITE);
                        MyBbqBleService myBbqBleService6 = MyBbqBleService.this;
                        myBbqBleService6.setCharacteristicNotification(myBbqBleService6.authResponseChar, true);
                        return;
                    }
                    str = MyBbqBleService.this.TAG;
                    str2 = "not found this uuid: " + BleUuids.SERVICE_BBQ;
                }
                Log.e(str, str2);
            }
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$j */
    class ScanCallback implements BluetoothAdapter.LeScanCallback {

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$j$a */
        class ConnectAfterScanRunnable implements Runnable {

            /* JADX INFO: renamed from: a */
            final /* synthetic */ BluetoothDevice device;

            ConnectAfterScanRunnable(BluetoothDevice bluetoothDevice) {
                this.device = bluetoothDevice;
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.connectToScannedDevice(this.device);
            }
        }

        ScanCallback() {
        }

        /* JADX INFO: renamed from: a */
        private int findManufacturerDataOffset(byte[] bArr) {
            int i = 0;
            while (i < bArr.length - 1) {
                if (bArr[i + 1] == -1) {
                    return i;
                }
                i += bArr[i] + 1;
            }
            return -1;
        }

        /* JADX INFO: renamed from: a */
        private void stopScanAndConnect(BluetoothDevice bluetoothDevice) {
            Log.e(MyBbqBleService.this.TAG, "stopLeScanAndConnect: ");
            MyBbqBleService.this.stopScanAndCancelTimer();
            MyBbqBleService.this.mainHandler.post(new ConnectAfterScanRunnable(bluetoothDevice));
            MyBbqBleService.this.targetDeviceAddress = bluetoothDevice.getAddress();
        }

        @Override // android.bluetooth.BluetoothAdapter.LeScanCallback
        public void onLeScan(BluetoothDevice bluetoothDevice, int i, byte[] bArr) {
            SharedPreferences.Editor editorPutBoolean;
            boolean z;
            SharedPreferences.Editor editor;
            int i2;
            int iFindManufacturerDataOffset;
            if (bluetoothDevice.getName() == null) {
                return;
            }
            String name = bluetoothDevice.getName();
            Log.i(MyBbqBleService.this.TAG, "onLeScan: " + name + ", addr: " + bluetoothDevice.getAddress());
            if (MyBbqBleService.this.thermometerModel.hasNoStoredAddress()) {
                Log.i(MyBbqBleService.this.TAG, "handleMessage: noaddress");
                if (MyBbqBleService.this.isExactMatch) {
                    String string = MyBbqBleService.this.sharedPrefs.getString("bbq_name", "");
                    try {
                        i2 = Integer.parseInt(string);
                    } catch (NumberFormatException unused) {
                        i2 = 0;
                    }
                    if (!name.startsWith("iBBQ")) {
                        if (!name.equals("GrillEye") || (iFindManufacturerDataOffset = findManufacturerDataOffset(bArr)) < 0) {
                            return;
                        }
                        int i3 = 0;
                        for (int i4 = 1; i4 <= 4; i4++) {
                            i3 += bArr[iFindManufacturerDataOffset + i4 + 1] & (255 << (i4 * 8));
                        }
                        Log.i(MyBbqBleService.this.TAG, "onLeScan: deviceID: " + i3);
                        int i5 = (bArr[iFindManufacturerDataOffset] + (-11)) / 2;
                        if (i2 != i3 || i5 != MyBbqBleService.this.sharedPrefs.getInt("PROBE_COUNT", -1)) {
                            return;
                        }
                    } else if (name.equals("iBBQ")) {
                        int iFindManufacturerDataOffset2 = findManufacturerDataOffset(bArr);
                        if (iFindManufacturerDataOffset2 < 0) {
                            return;
                        }
                        int i6 = 0;
                        for (int i7 = 1; i7 <= 4; i7++) {
                            i6 += bArr[iFindManufacturerDataOffset2 + i7 + 1] & (255 << (i7 * 8));
                        }
                        Log.i(MyBbqBleService.this.TAG, "onLeScan: deviceID: " + i6);
                        int i8 = (bArr[iFindManufacturerDataOffset2] + (-11)) / 2;
                        if (i2 != i6 || i8 != MyBbqBleService.this.sharedPrefs.getInt("PROBE_COUNT", -1)) {
                            return;
                        }
                    } else {
                        if (!name.equals("iBBQ" + string)) {
                            return;
                        }
                        Log.i(MyBbqBleService.this.TAG, "onLeScan:not have data 准备执行这个方法connect(device)");
                        editorPutBoolean = MyBbqBleService.this.prefsEditor.putBoolean("scan_have_data", false);
                    }
                    Log.i(MyBbqBleService.this.TAG, "onLeScan:have data 准备执行这个方法connect(device)");
                    editorPutBoolean = MyBbqBleService.this.prefsEditor.putBoolean("scan_have_data", true);
                } else {
                    Log.i(MyBbqBleService.this.TAG, "onLeScan: isnotmatch");
                    Log.i(MyBbqBleService.this.TAG, "onLeScan: isnotqtech");
                    if (name.startsWith("iBBQ")) {
                        Log.i(MyBbqBleService.this.TAG, "onLeScan: found bbq not exactmatch 准备执行这个方法connect(device)");
                        if (name.equals("iBBQ")) {
                            Log.i(MyBbqBleService.this.TAG, "onLeScan: equalbbq");
                            int iFindManufacturerDataOffset3 = findManufacturerDataOffset(bArr);
                            Log.i(MyBbqBleService.this.TAG, "onLeScan: startIndex: " + iFindManufacturerDataOffset3);
                            if (iFindManufacturerDataOffset3 >= 0) {
                                MyBbqBleService.this.prefsEditor.putBoolean("scan_have_data", true).apply();
                                Log.i(MyBbqBleService.this.TAG, "onLeScan: putCount: " + MyBbqBleService.this.needsProbeCountDetection);
                                if (MyBbqBleService.this.needsProbeCountDetection) {
                                    MyBbqBleService.this.prefsEditor.putInt("PROBE_COUNT", (bArr[iFindManufacturerDataOffset3] - 11) / 2).commit();
                                }
                            } else {
                                Log.i(MyBbqBleService.this.TAG, "onLeScan: notequalbbq");
                                editor = MyBbqBleService.this.prefsEditor;
                                z = false;
                            }
                        } else {
                            z = false;
                            editor = MyBbqBleService.this.prefsEditor;
                        }
                        editorPutBoolean = editor.putBoolean("scan_have_data", z);
                    } else {
                        Log.i(MyBbqBleService.this.TAG, "onLeScan: found bbq not exactmatch 准备执行这个方法connect(device)");
                        if (!name.equals("GrillEye")) {
                            return;
                        } else {
                            editorPutBoolean = findManufacturerDataOffset(bArr) >= 0 ? MyBbqBleService.this.prefsEditor.putBoolean("scan_have_data", true) : MyBbqBleService.this.prefsEditor.putBoolean("scan_have_data", false);
                        }
                    }
                }
                editorPutBoolean.apply();
            } else {
                Log.e("tag", "has address");
                if (!bluetoothDevice.getAddress().equals(MyBbqBleService.this.thermometerModel.getStoredAddress())) {
                    return;
                }
                if (MyBbqBleService.this.sharedPrefs.getBoolean("scan_have_data", false)) {
                    MyBbqBleService.this.stopDisconnectTimeout();
                    MyBbqBleService.this.alarmManager.triggerAlarm(0);
                    MyBbqBleService.this.sendBroadcast(new Intent("com.example.bbqtemperature.SERVICE_CONNECT_BROADCAST"));
                    Intent intent = new Intent("com.example.bbqtemperature.SERVICE_RSSI");
                    intent.putExtra("INTENT_RSSI", i);
                    MyBbqBleService.this.sendBroadcast(intent);
                    Log.i(MyBbqBleService.this.TAG, "onLeScan: isdisconnect: " + MyBbqBleService.this.thermometerModel.isDisconnected());
                    if (!MyBbqBleService.this.thermometerModel.isDisconnected()) {
                        MyBbqBleService.this.startDisconnectTimeout();
                    }
                    MyBbqBleService.this.thermometerModel.setReconnecting();
                    int iFindManufacturerDataOffset4 = findManufacturerDataOffset(bArr);
                    int i9 = bArr[iFindManufacturerDataOffset4] - 11;
                    Log.i(MyBbqBleService.this.TAG, "handleMessage: scanrecord: " + ((int) bArr[iFindManufacturerDataOffset4]) + ", length: " + i9);
                    for (int i10 = 0; i10 < i9; i10 += 2) {
                        Double.isNaN(MyBbqBleService.readLittleEndianShort(bArr, iFindManufacturerDataOffset4 + 11 + 1 + i10));
                        short sRound = (short) Math.round(r8 / 10.0d);
                        Log.i(MyBbqBleService.this.TAG, "handleMessage: t: " + ((int) sRound));
                        if (sRound < MyBbqBleService.this.minValidTemp || sRound > MyBbqBleService.this.MAX_VALID_TEMP) {
                            MyBbqBleService myBbqBleService = MyBbqBleService.this;
                            myBbqBleService.sendTemperatureBroadcast(myBbqBleService.PROBE_NODATA_INTENTS[i10 / 2]);
                        } else {
                            MyBbqBleService myBbqBleService2 = MyBbqBleService.this;
                            int i11 = i10 / 2;
                            myBbqBleService2.sendProbeReadingBroadcast(myBbqBleService2.PROBE_TEMP_INTENTS[i11], sRound);
                            MyBbqBleService.this.temperatureRecorder.recordTemperature(i11 + 1, sRound);
                        }
                    }
                    if (i <= -90) {
                        return;
                    }
                    String str = MyBbqBleService.this.TAG;
                    StringBuilder sb = new StringBuilder();
                    sb.append("handleMessage: rssi > CONNECT_RSSI?: ");
                    sb.append(i > -90);
                    Log.i(str, sb.toString());
                } else {
                    Log.e("connect", "fanfu 连接");
                }
            }
            stopScanAndConnect(bluetoothDevice);
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$k */
    class EnableTempNotifyRunnable implements Runnable {
        EnableTempNotifyRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            if (MyBbqBleService.this.isBluetoothEnabled) {
                MyBbqBleService myBbqBleService = MyBbqBleService.this;
                myBbqBleService.setCharacteristicNotification(myBbqBleService.temperatureDataChar, true);
                Log.e("tag", "open ff4 notification");
            }
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$l */
    class RssiPollRunnable implements Runnable {
        RssiPollRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            if (MyBbqBleService.this.bluetoothGatt == null || MyBbqBleService.this.commandWriteChar == null || !MyBbqBleService.this.isBluetoothEnabled || !MyBbqBleService.this.thermometerModel.isConnected()) {
                return;
            }
            MyBbqBleService.this.bluetoothGatt.readRemoteRssi();
            MyBbqBleService.this.mainHandler.postDelayed(this, 2000L);
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$m */
    class ReadFwVersionRunnable implements Runnable {
        ReadFwVersionRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendReadFwVersionCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$n */
    class ReadFwStringRunnable implements Runnable {
        ReadFwStringRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.readFirmwareVersionString();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$o */
    class EnableRealtimeTempRunnable implements Runnable {
        EnableRealtimeTempRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendEnableRealtimeTempCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$p */
    class ReadBatteryVoltageRunnable implements Runnable {
        ReadBatteryVoltageRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            MyBbqBleService.this.sendReadBatteryCommand();
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q */
    class IntentReceiver extends BroadcastReceiver {

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$a */
        class SetTargetTempRunnable implements Runnable {

            /* JADX INFO: renamed from: a */
            final /* synthetic */ byte probeIndex;

            /* JADX INFO: renamed from: b */
            final /* synthetic */ short lowTemp;

            /* JADX INFO: renamed from: c */
            final /* synthetic */ short highTemp;

            SetTargetTempRunnable(byte b2, short s, short s2) {
                this.probeIndex = b2;
                this.lowTemp = s;
                this.highTemp = s2;
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendBroadcastAction(this.probeIndex, this.lowTemp, this.highTemp);
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$b */
        class ReadBatteryRunnable implements Runnable {
            ReadBatteryRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendReadBatteryCommand();
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$c */
        class SetUnitRunnable implements Runnable {
            SetUnitRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendSetUnitCommand();
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$d */
        class SetAlarmRunnable implements Runnable {
            SetAlarmRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendSetAlarmCommand();
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$e */
        class FactoryResetRunnable implements Runnable {
            FactoryResetRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendFactoryResetCommand();
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$f */
        class ResetProbeTargetRunnable implements Runnable {

            /* JADX INFO: renamed from: a */
            final /* synthetic */ Byte probeIndex;

            ResetProbeTargetRunnable(Byte b2) {
                this.probeIndex = b2;
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendBroadcastAction(this.probeIndex.byteValue(), (short) -3000, (short) 3020);
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$g */
        class ResetProbeRunnable implements Runnable {

            /* JADX INFO: renamed from: a */
            final /* synthetic */ Byte probeIndex;

            ResetProbeRunnable(Byte b2) {
                this.probeIndex = b2;
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.enableNotifications(this.probeIndex.byteValue());
            }
        }

        /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$q$h */
        class SetCoolingTimeRunnable implements Runnable {
            SetCoolingTimeRunnable() {
            }

            @Override // java.lang.Runnable
            public void run() {
                MyBbqBleService.this.sendSetCoolingTimeCommand();
            }
        }

        IntentReceiver() {
        }

        @Override // android.content.BroadcastReceiver
        public void onReceive(Context context, Intent intent) {
            String str;
            String str2;
            String action = intent.getAction();
            if (action.equals("android.bluetooth.adapter.action.STATE_CHANGED")) {
                int intExtra = intent.getIntExtra("android.bluetooth.adapter.extra.STATE", -1);
                if (intExtra == 12) {
                    MyBbqBleService.this.isBluetoothEnabled = true;
                    MyBbqBleService.this.startScanWithRetry();
                    return;
                } else {
                    if (intExtra != 13) {
                        return;
                    }
                    MyBbqBleService.this.isBluetoothEnabled = false;
                    MyBbqBleService.this.disconnectAndCloseGatt();
                    return;
                }
            }
            if (!action.equals("com.example.bbqtemperature.SERVICE_TARGETTEMP")) {
                if (action.equals("com.example.bbqtemperature.SERVICE_READDY")) {
                    if (MyBbqBleService.this.bluetoothGatt == null || MyBbqBleService.this.commandWriteChar == null || !MyBbqBleService.this.isBluetoothEnabled || !MyBbqBleService.this.thermometerModel.isConnected()) {
                        return;
                    }
                    try {
                        MyBbqBleService.this.commandQueue.add(new ReadBatteryRunnable());
                    } catch (Exception e) {
                        e.printStackTrace();
                    }
                    if (MyBbqBleService.this.commandQueue.size() == 1) {
                        MyBbqBleService.this.sendReadBatteryCommand();
                        return;
                    }
                    return;
                }
                if (action.equals("com.example.bbqtemperature.SERVICE_SETUNIT")) {
                    if (MyBbqBleService.this.thermometerModel.isConnected()) {
                        MyBbqBleService.this.commandQueue.add(new SetUnitRunnable());
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.sendSetUnitCommand();
                            return;
                        }
                        return;
                    }
                } else if (action.equals("com.example.bbqtemperature.action_device_alarm")) {
                    if (MyBbqBleService.this.thermometerModel.isConnected()) {
                        MyBbqBleService.this.commandQueue.add(new SetAlarmRunnable());
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.sendSetAlarmCommand();
                            return;
                        }
                        return;
                    }
                } else if (action.equals("com.example.bbqtemperature.REFRESH_SER")) {
                    if (MyBbqBleService.this.thermometerModel.isConnected()) {
                        MyBbqBleService.this.commandQueue.add(new FactoryResetRunnable());
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.sendFactoryResetCommand();
                            return;
                        }
                        return;
                    }
                    str = MyBbqBleService.this.TAG;
                    str2 = "onReceive: forceconnect setfuwei";
                } else if (action.equals("com.example.bbqtemperature.REFRESH_PROBE")) {
                    Log.i(MyBbqBleService.this.TAG, "onReceive: getaction: refresh_probe");
                    if (MyBbqBleService.this.thermometerModel.isConnected()) {
                        Byte bValueOf = Byte.valueOf((byte) (intent.getByteExtra("INTENT_DATA_ID", (byte) 1) - 1));
                        MyBbqBleService.this.commandQueue.add(new ResetProbeTargetRunnable(bValueOf));
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.sendBroadcastAction(bValueOf.byteValue(), (short) -3000, (short) 3020);
                        }
                        MyBbqBleService.this.commandQueue.add(new ResetProbeRunnable(bValueOf));
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.enableNotifications(bValueOf.byteValue());
                            return;
                        }
                        return;
                    }
                    str = MyBbqBleService.this.TAG;
                    str2 = "onReceive: forceconnect settargettemp 0";
                } else {
                    if (!action.equals("com.example.bbqtemperature.LENG_QUE")) {
                        return;
                    }
                    if (MyBbqBleService.this.thermometerModel.isConnected()) {
                        MyBbqBleService.this.commandQueue.add(new SetCoolingTimeRunnable());
                        if (MyBbqBleService.this.commandQueue.size() == 1) {
                            MyBbqBleService.this.sendSetCoolingTimeCommand();
                            return;
                        }
                        return;
                    }
                    str = MyBbqBleService.this.TAG;
                    str2 = "onReceive: forceconnect setcoolingtime";
                }
                Log.i(MyBbqBleService.this.TAG, "onReceive: forceconnect setunit");
                return;
            }
            byte byteExtra = intent.getByteExtra("INTENT_DATA_ID", (byte) 1);
            short shortExtra = intent.getShortExtra("INTENT_DATA_COUNT", (short) -3000);
            short shortExtra2 = intent.getShortExtra("INTENT_DATA_HINT", (short) 3020);
            Log.i(MyBbqBleService.this.TAG, "temp>>>low: " + ((int) shortExtra) + ", temp: " + ((int) shortExtra2));
            if (MyBbqBleService.this.thermometerModel.isConnected()) {
                MyBbqBleService.this.commandQueue.add(new SetTargetTempRunnable(byteExtra, shortExtra, shortExtra2));
                if (MyBbqBleService.this.commandQueue.size() == 1) {
                    MyBbqBleService.this.sendBroadcastAction(byteExtra, shortExtra, shortExtra2);
                    return;
                }
                return;
            }
            str = MyBbqBleService.this.TAG;
            str2 = "onReceive: forceconnect settargettemp";
            Log.i(str, str2);
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$r */
    class DisconnectTimeoutRunnable implements Runnable {
        DisconnectTimeoutRunnable() {
        }

        @Override // java.lang.Runnable
        public void run() {
            Log.i(MyBbqBleService.this.TAG, "run: disconnect isbackground");
            AppUtils.isInBackground(MyBbqBleService.this);
            MyBbqBleService.this.thermometerModel.setConnected(false);
            MyBbqBleService.this.thermometerModel.sendBroadcast(new Intent("com.example.bbqtemperature.SERVICE_CONNECT_FAILED"));
        }
    }

    /* JADX INFO: renamed from: com.example.bbqtemperature.service.MyBbqBleService$s */
    class ScanRetryTimerTask extends TimerTask {
        ScanRetryTimerTask() {
        }

        @Override // java.util.TimerTask, java.lang.Runnable
        public void run() {
            Log.w(MyBbqBleService.this.TAG, "times is " + MyBbqBleService.this.scanRetryCount);
            int i = MyBbqBleService.this.scanRetryCount;
            if (i != 0) {
                if (i != 1 && i != 2 && i != 3 && i != 4) {
                    if (i == 5) {
                        MyBbqBleService.this.bluetoothAdapter.stopLeScan(MyBbqBleService.this.scanCallback);
                        Log.i(MyBbqBleService.this.TAG, "run: stop scan");
                    }
                    MyBbqBleService.this.scanRetryCount = -1;
                }
            } else if (AppUtils.isInBackground(MyBbqBleService.this)) {
                MyBbqBleService.this.connectByAddress();
                MyBbqBleService.this.stopScanAndCancelTimer();
            } else {
                MyBbqBleService.this.mainHandler.sendEmptyMessage(22);
                Log.i(MyBbqBleService.this.TAG, "run: start scan");
            }
            MyBbqBleService.incrementScanRetryCount(MyBbqBleService.this);
        }
    }

    /* JADX INFO: renamed from: W */
    static /* synthetic */ int incrementScanRetryCount(MyBbqBleService myBbqBleService) {
        int i = myBbqBleService.scanRetryCount;
        myBbqBleService.scanRetryCount = i + 1;
        return i;
    }

    /* JADX INFO: renamed from: a */
    public static short readLittleEndianShort(byte[] data, int offset) {
        if (data.length <= offset) {
            return (short) 0;
        }
        return (short) ((data[offset + 0] & 255) | (data[offset + 1] << 8));
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void enableNotifications(byte probeIndex) {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "fuwei 1");
        byte[] bArr = {4, probeIndex, 0, 0, 0, 0};
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(bArr);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void sendBroadcastAction(byte probeIndex, short lowTemp, short s) {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "set targetTemp");
        byte[] bArr = {1, probeIndex, (byte) (lowTemp & 255), (byte) (lowTemp >> 8), (byte) (s & 255), (byte) (s >> 8)};
        Log.e(this.TAG, "low: " + ((int) lowTemp) + ",temp: " + ((int) s));
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(bArr);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void connectToScannedDevice(BluetoothDevice bluetoothDevice) {
        disconnectAndCloseGatt();
        Log.e("connect", "准备连接了");
        this.bluetoothGatt = bluetoothDevice.connectGatt(this, false, this.gattCallback);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void setCharacteristicNotification(BluetoothGattCharacteristic bluetoothGattCharacteristic, boolean enable) {
        String str;
        String str2;
        if (this.bluetoothAdapter == null || this.bluetoothGatt == null) {
            str = this.TAG;
            str2 = "setNotification is not done";
        } else {
            Log.e(this.TAG, "mBluetoothGatt: " + this.bluetoothGatt);
            Log.e(this.TAG, "characteristic: " + bluetoothGattCharacteristic);
            this.bluetoothGatt.setCharacteristicNotification(bluetoothGattCharacteristic, enable);
            BluetoothGattDescriptor descriptor = bluetoothGattCharacteristic.getDescriptor(UUID.fromString("00002902-0000-1000-8000-00805f9b34fb"));
            if (enable) {
                descriptor.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
            } else {
                descriptor.setValue(BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE);
            }
            this.bluetoothGatt.writeDescriptor(descriptor);
            str = this.TAG;
            str2 = "setNotification done";
        }
        Log.e(str, str2);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void sendTemperatureBroadcast(String str) {
        sendBroadcast(new Intent(str));
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: a */
    public void sendProbeReadingBroadcast(String str, short s) {
        Intent intent = new Intent(str);
        intent.putExtra("INTENT_DIANYA", s);
        sendBroadcast(intent);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: b */
    public void sendAutoPairCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "autoPair: ");
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.pairingWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_AUTO_PAIR);
        this.bluetoothGatt.writeCharacteristic(this.pairingWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: c */
    public void connectByAddress() {
        String str;
        String str2;
        disconnectAndCloseGatt();
        BluetoothDevice remoteDevice = this.bluetoothAdapter.getRemoteDevice(this.targetDeviceAddress);
        Log.i(this.TAG, this.targetDeviceAddress);
        if (remoteDevice != null) {
            Log.e("连接", "connectToDevice()执行了连接");
            this.bluetoothGatt = remoteDevice.connectGatt(this, false, this.gattCallback);
            str = this.TAG;
            str2 = "mBluetoothGatt: " + this.bluetoothGatt;
        } else {
            str = this.TAG;
            str2 = "getRemoteDevice is null";
        }
        Log.e(str, str2);
    }

    /* JADX INFO: renamed from: d */
    private void disconnectGatt() {
        BluetoothGatt bluetoothGatt = this.bluetoothGatt;
        if (bluetoothGatt != null) {
            bluetoothGatt.disconnect();
        }
    }

    /* JADX INFO: renamed from: e */
    private boolean isCelsiusDefault() {
        return false;
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: f */
    public void sendEnableRealtimeTempCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_ENABLE_REALTIME_TEMP);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
        Log.i("tag", "open ff5 temp");
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: g */
    public void sendManualPairCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "handPair: ");
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.pairingWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_MANUAL_PAIR);
        this.bluetoothGatt.writeCharacteristic(this.pairingWriteChar);
        sendTemperatureBroadcast("com.example.bbqtemperature.PAIR_WAIT");
    }

    /* JADX INFO: renamed from: h */
    private void initCommandQueue() {
        this.commandQueue.add(new ReadFwVersionRunnable());
        this.commandQueue.add(new ReadFwStringRunnable());
        this.commandQueue.add(new EnableRealtimeTempRunnable());
        this.commandQueue.add(new ReadBatteryVoltageRunnable());
        this.commandQueue.add(new SetUnitRunnable());
        this.commandQueue.add(new SetDeviceAlarmRunnable());
        this.commandQueue.add(new SetCoolingTimeRunnable());
        this.commandQueue.add(new SendSilenceCommandRunnable());
        Log.e(this.TAG, "init queue size: " + this.commandQueue.size());
    }

    /* JADX INFO: renamed from: i */
    private boolean initBluetooth() {
        if (this.bluetoothManager == null) {
            BluetoothManager bluetoothManager = (BluetoothManager) getSystemService("bluetooth");
            this.bluetoothManager = bluetoothManager;
            if (bluetoothManager == null) {
                return false;
            }
        }
        BluetoothAdapter adapter = this.bluetoothManager.getAdapter();
        this.bluetoothAdapter = adapter;
        return adapter != null;
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: j */
    public void onConnectedInit() {
        initCommandQueue();
        this.mainHandler.post(new EnableTempNotifyRunnable());
        this.mainHandler.postDelayed(new RssiPollRunnable(), 1000L);
        this.mainHandler.postDelayed(this.batteryPollRunnable, 10000L);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: k */
    public void sendReadBatteryCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "read dianya");
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_READ_BATTERY);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: l */
    public void readFirmwareVersionString() {
        this.bluetoothGatt.readCharacteristic(this.firmwareVersionChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: m */
    public void sendReadFwVersionCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "read versions");
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_READ_FW_VERSION);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: n */
    public void sendSilenceCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_SILENCE);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: o */
    public void sendSetCoolingTimeCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        short s = (short) this.sharedPrefs.getInt("AUTO_MINUTE", 1);
        Log.i(this.TAG, "setCoolingTime: " + ((int) s));
        short s2 = (short) (s * 60);
        byte[] bArr = {3, -1, (byte) (s2 & 255), (byte) (s2 >>> 8), 0, 0};
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        bluetoothGattCharacteristic.setValue(bArr);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: p */
    public void sendSetAlarmCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "set unit");
        boolean z = this.sharedPrefs.getBoolean("IS_DEVICE_ALARM", true);
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        if (z) {
            bluetoothGattCharacteristic.setValue(this.CMD_ALARM_ENABLE);
        } else {
            bluetoothGattCharacteristic.setValue(this.CMD_ALARM_DISABLE);
        }
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: q */
    public void sendFactoryResetCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "fuwei");
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null) {
            return;
        }
        bluetoothGattCharacteristic.setValue(this.CMD_FACTORY_RESET);
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: r */
    public void sendSetUnitCommand() {
        BluetoothGattCharacteristic bluetoothGattCharacteristic;
        Log.i(this.TAG, "set unit");
        boolean isFahrenheit = this.sharedPrefs.getBoolean("UNIT_FLAG", isCelsiusDefault());
        if (this.bluetoothGatt == null || (bluetoothGattCharacteristic = this.commandWriteChar) == null || !this.isBluetoothEnabled) {
            return;
        }
        if (isFahrenheit) {
            bluetoothGattCharacteristic.setValue(this.CMD_SET_FAHRENHEIT);
        } else {
            bluetoothGattCharacteristic.setValue(this.CMD_SET_CELSIUS);
        }
        this.bluetoothGatt.writeCharacteristic(this.commandWriteChar);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: s */
    public void startDisconnectTimeout() {
        Log.i(this.TAG, "startDisconnectTimeDown: ");
        DisconnectTimeoutRunnable disconnectTimeoutRunnable = this.disconnectTimeoutRunnable;
        if (disconnectTimeoutRunnable != null) {
            this.mainHandler.removeCallbacks(disconnectTimeoutRunnable);
            this.disconnectTimeoutRunnable = null;
        }
        DisconnectTimeoutRunnable disconnectTimeoutRunnable2 = new DisconnectTimeoutRunnable();
        this.disconnectTimeoutRunnable = disconnectTimeoutRunnable2;
        this.mainHandler.postDelayed(disconnectTimeoutRunnable2, this.disconnectTimeoutMs);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: t */
    public void startScanWithRetry() {
        stopScanAndCancelTimer();
        Timer timer = new Timer();
        this.scanRetryTimer = timer;
        timer.schedule(new ScanRetryTimerTask(), 200L, 1500L);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: u */
    public void stopDisconnectTimeout() {
        Log.i(this.TAG, "stopDisconnectTimeDown: ");
        DisconnectTimeoutRunnable disconnectTimeoutRunnable = this.disconnectTimeoutRunnable;
        if (disconnectTimeoutRunnable != null) {
            this.mainHandler.removeCallbacks(disconnectTimeoutRunnable);
        }
        this.disconnectTimeoutRunnable = null;
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: v */
    public void stopScanAndCancelTimer() {
        if (this.scanRetryTimer != null) {
            Log.e(this.TAG, "stopTimeScan: ");
            this.scanRetryTimer.cancel();
            this.scanRetryTimer = null;
            this.scanRetryCount = 0;
        }
        this.bluetoothAdapter.stopLeScan(this.scanCallback);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* JADX INFO: renamed from: w */
    public void startPairingSequence() {
        this.commandQueue.clear();
        Log.i(this.TAG, "yanZheng: isExactMatch: " + this.isExactMatch);
        if (this.isExactMatch) {
            this.commandQueue.add(new AutoPairRunnable());
            if (this.commandQueue.size() == 1) {
                sendAutoPairCommand();
                return;
            }
            return;
        }
        this.commandQueue.add(new ManualPairRunnable());
        if (this.commandQueue.size() == 1) {
            sendManualPairCommand();
        }
    }

    /* JADX INFO: renamed from: a */
    public void disconnectAndCloseGatt() {
        disconnectGatt();
        BluetoothGatt bluetoothGatt = this.bluetoothGatt;
        if (bluetoothGatt != null) {
            bluetoothGatt.close();
            this.bluetoothGatt = null;
            Log.e("TAG", "close执行！！！");
        }
    }

    @Override // android.app.Service
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override // android.app.Service
    public void onCreate() {
        this.disconnectTimeoutMs = 20000;
        this.thermometerModel = BbqThermometer.getInstance();
        this.alarmManager = ProbeAlarmManager.getInstance(this);
        this.temperatureRecorder = TemperatureRecorder.getInstance();
        Log.i(this.TAG, "onCreate: ");
        this.bluetoothGatt = null;
        SharedPreferences sharedPreferences = getSharedPreferences("SHAR_DATA_BBQ_120", 0);
        this.sharedPrefs = sharedPreferences;
        this.storedPairingKey = sharedPreferences.getInt("MIYAO", -1);
        int i = this.sharedPrefs.getInt("PROBE_COUNT", -1);
        this.storedProbeCount = i;
        this.needsProbeCountDetection = i == -1 || this.thermometerModel.hasNoStoredAddress();
        Log.i(this.TAG, "onCreate: putCount: " + this.needsProbeCountDetection);
        this.sharedPrefs.getBoolean("FIRST_UNIT", true);
        this.firmwareMajor = this.sharedPrefs.getInt("mainVersions", 1);
        int i2 = this.sharedPrefs.getInt("secondVersions", 0);
        this.firmwareMinor = i2;
        int i3 = this.firmwareMajor;
        if (i3 > 3 || (i3 == 3 && i2 >= 2)) {
            this.minValidTemp = 0;
        } else {
            this.minValidTemp = 1;
        }
        this.prefsEditor = this.sharedPrefs.edit();
        initBluetooth();
        this.intentReceiver = new IntentReceiver();
        IntentFilter intentFilter = new IntentFilter();
        intentFilter.addAction("com.example.bbqtemperature.SERVICE_TARGETTEMP");
        intentFilter.addAction("com.example.bbqtemperature.SERVICE_READDY");
        intentFilter.addAction("com.example.bbqtemperature.SERVICE_SETUNIT");
        intentFilter.addAction("com.example.bbqtemperature.action_device_alarm");
        intentFilter.addAction("com.example.bbqtemperature.SERVICE_OPEN_DATA");
        intentFilter.addAction("com.example.bbqtemperature.SERVICE_CONNECT_FAILED");
        intentFilter.addAction("com.example.bbqtemperature.REFRESH_SER");
        intentFilter.addAction("com.example.bbqtemperature.REFRESH_PROBE");
        intentFilter.addAction("com.example.bbqtemperature.REFRESH_ALARM_TIME");
        intentFilter.addAction("com.example.bbqtemperature.LENG_QUE");
        intentFilter.addAction("android.bluetooth.adapter.action.STATE_CHANGED");
        registerReceiver(this.intentReceiver, intentFilter);
        super.onCreate();
    }

    @Override // android.app.Service
    public void onDestroy() {
        Log.e(this.TAG, "service onDestroy");
        stopForeground(true);
        this.commandQueue.clear();
        this.isBluetoothEnabled = false;
        this.thermometerModel.setConnected(false);
        if (this.bluetoothAdapter != null) {
            stopScanAndCancelTimer();
        }
        stopDisconnectTimeout();
        this.disconnectTimeoutRunnable = null;
        disconnectAndCloseGatt();
        unregisterReceiver(this.intentReceiver);
        super.onDestroy();
    }

    @Override // android.app.Service
    public int onStartCommand(Intent intent, int i, int i2) {
        Log.e("TAG", "开始服务onStratCommand");
        NotificationManager notificationManager = (NotificationManager) getSystemService("notification");
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel notificationChannel = new NotificationChannel("BLE Service", "BLE Service", 4);
            notificationChannel.enableLights(false);
            notificationChannel.enableVibration(false);
            notificationChannel.setVibrationPattern(new long[]{0});
            notificationChannel.setSound(null, null);
            notificationManager.createNotificationChannel(notificationChannel);
        }
        NotificationCompat.b bVar = new NotificationCompat.b(this, "BLE Service");
        PendingIntent activity = PendingIntent.getActivity(this, 0, new Intent(this, (Class<?>) BbqMainActivity.class), 0);
        bVar.a(BitmapFactory.decodeResource(getResources(), R.mipmap.ic_launcher));
        bVar.setOngoing(R.mipmap.ic_launcher);
        bVar.a(getString(R.string.app_name) + " " + getString(R.string.notification_title));
        bVar.a(activity);
        bVar.a(System.currentTimeMillis());
        bVar.a(true);
        startForeground(935, bVar.setWhen());
        new BbqPresetRepository(this);
        if (intent != null) {
            this.isExactMatch = intent.getBooleanExtra("isExactMatch", true);
        }
        String storedAddress = this.thermometerModel.getStoredAddress();
        this.targetDeviceAddress = storedAddress;
        if (storedAddress.equals("NO_ADDRESS")) {
            Log.e("TAG", "准备打开扫描Starts a scan for Bluetooth LE devices");
            this.bluetoothAdapter.startLeScan(this.scanCallback);
        } else {
            connectByAddress();
        }
        return super.onStartCommand(intent, i, i2);
    }
}
