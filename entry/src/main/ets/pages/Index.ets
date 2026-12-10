import { common } from '@kit.AbilityKit';
import { DataManager } from '../manager/DataManager';
import {
  DeviceState, Environment, Rule, Scene, LogEntry, Action, Condition,
  defaultEnvironment
} from '../model/Models';

function metricName(metric: string): string {
  if (metric === 'temp') {
    return '温度';
  }
  if (metric === 'humidity') {
    return '湿度';
  }
  return '光照';
}

@Entry
@Component
struct Index {
  private manager = DataManager.getInstance();

  @State devices: DeviceState[] = [];
  @State env: Environment = defaultEnvironment();
  @State rules: Rule[] = [];
  @State scenes: Scene[] = [];
  @State logs: LogEntry[] = [];
  @State showRuleForm: boolean = false;

  // 规则表单
  @State formName: string = '';
  @State formMetric: 'temp' | 'humidity' | 'light' = 'temp';
  @State formOp: '>' | '<' | '=' = '>';
  @State formThreshold: string = '';
  @State formDevice: string = 'light';
  @State formAction: string = 'on';
  @State formValue: string = '';

  private timerId: number = -1;

  async aboutToAppear(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await this.manager.init(context);
    this.refresh();
    this.timerId = setInterval(() => {
      this.manager.mockEnvTick();
      this.manager.evaluate();
      this.manager.saveAll();
      this.refresh();
    }, 5000);
  }

  aboutToDisappear(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
    }
  }

  refresh(): void {
    this.devices = this.manager.getDevices();
    this.env = this.manager.env;
    this.rules = this.manager.getRules();
    this.scenes = this.manager.getScenes();
    this.logs = this.manager.getLogs();
  }

  // ---------- 设备操作 ----------

  private onDeviceToggle(id: string, on: boolean): void {
    this.manager.applyAction({ deviceId: id, action: 'on', value: on });
    this.manager.saveAll();
    this.refresh();
  }

  private onBrightness(id: string, value: number): void {
    this.manager.applyAction({ deviceId: id, action: 'brightness', value: value });
    this.manager.saveAll();
    this.refresh();
  }

  private onAirconMode(id: string, index: number): void {
    const mode = index === 0 ? 'cool' : index === 1 ? 'fan' : 'heat';
    this.manager.applyAction({ deviceId: id, action: 'mode', value: mode });
    this.manager.saveAll();
    this.refresh();
  }

  private onAirconTemp(id: string, value: number): void {
    this.manager.applyAction({ deviceId: id, action: 'targetTemp', value: value });
    this.manager.saveAll();
    this.refresh();
  }

  private onAirconSpeed(id: string, index: number): void {
    const speed = index === 0 ? 'low' : index === 1 ? 'mid' : 'high';
    this.manager.applyAction({ deviceId: id, action: 'speed', value: speed });
    this.manager.saveAll();
    this.refresh();
  }

  private onCurtain(id: string, value: number): void {
    this.manager.applyAction({ deviceId: id, action: 'openPercent', value: value });
    this.manager.saveAll();
    this.refresh();
  }

  private onDoorToggle(id: string, locked: boolean): void {
    this.manager.applyAction({ deviceId: id, action: 'locked', value: locked });
    this.manager.saveAll();
    this.refresh();
  }

  private airconModeIndex(mode?: string): number {
    if (mode === 'fan') {
      return 1;
    }
    if (mode === 'heat') {
      return 2;
    }
    return 0;
  }

  private airconSpeedIndex(speed?: string): number {
    if (speed === 'mid') {
      return 1;
    }
    if (speed === 'high') {
      return 2;
    }
    return 0;
  }

  // ---------- 规则文本 ----------

  private conditionText(cond: Condition): string {
    return `${metricName(cond.metric)} ${cond.operator} ${cond.threshold}`;
  }

  private actionText(a: Action): string {
    const dev = this.devices.find((d: DeviceState) => d.id === a.deviceId);
    const name = dev ? dev.name : a.deviceId;
    switch (a.action) {
      case 'on':
        return `${name} ${a.value ? '开启' : '关闭'}`;
      case 'brightness':
        return `${name} 亮度${a.value}%`;
      case 'mode':
        return `${name} 模式=${a.value}`;
      case 'targetTemp':
        return `${name} 温度${a.value}℃`;
      case 'speed':
        return `${name} 风速=${a.value}`;
      case 'openPercent':
        return `${name} 开合${a.value}%`;
      case 'locked':
        return `${name} ${a.value ? '上锁' : '解锁'}`;
      default:
        return `${name} ${a.action}`;
    }
  }

  // ---------- 规则表单 ----------

  private parseValue(): number | string | boolean {
    if (this.formAction === 'on' || this.formAction === 'locked') {
      return this.formValue.trim() === 'true';
    }
    if (this.formAction === 'brightness' || this.formAction === 'targetTemp' || this.formAction === 'openPercent') {
      return Number(this.formValue);
    }
    return this.formValue;
  }

  private resetForm(): void {
    this.formName = '';
    this.formMetric = 'temp';
    this.formOp = '>';
    this.formThreshold = '';
    this.formDevice = 'light';
    this.formAction = 'on';
    this.formValue = '';
  }

  private submitRule(): void {
    const threshold = Number(this.formThreshold);
    if (!this.formName.trim() || Number.isNaN(threshold)) {
      return;
    }
    const action: Action = {
      deviceId: this.formDevice,
      action: this.formAction,
      value: this.parseValue()
    };
    const rule: Rule = {
      id: `rule_${Date.now()}`,
      name: this.formName.trim(),
      enabled: true,
      conditions: [{ metric: this.formMetric, operator: this.formOp, threshold: threshold }],
      actions: [action]
    };
    this.manager.addRule(rule);
    this.manager.saveAll();
    this.refresh();
    this.showRuleForm = false;
    this.resetForm();
  }

  // ---------- 情景 ----------

  private runScene(sceneId: string): void {
    this.manager.applyScene(sceneId);
    this.manager.saveAll();
    this.refresh();
  }

  @Builder
  deviceCard(device: DeviceState) {
    Column() {
      Row() {
        Text(device.name)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
        Blank()
        if (device.on !== undefined) {
          Toggle({ type: ToggleType.Switch, isOn: device.on })
            .onChange((on: boolean) => {
              this.onDeviceToggle(device.id, on);
            })
        }
      }
      .width('100%')

      if (device.id === 'light') {
        Row() {
          Text('亮度').fontSize(14).fontColor('#555')
          Slider({ value: device.brightness ?? 0, min: 0, max: 100, style: SliderStyle.OutSet })
            .layoutWeight(1)
            .onChange((v: number) => {
              this.onBrightness(device.id, v);
            })
          Text(`${device.brightness ?? 0}%`).fontSize(14)
        }
        .width('100%')
        .margin({ top: 8 })
      }

      if (device.id === 'aircon') {
        Row() {
          Select([{ value: '制冷' }, { value: '送风' }, { value: '制热' }])
            .selected(this.airconModeIndex(device.mode))
            .onSelect((index: number) => {
              this.onAirconMode(device.id, index);
            })
          Blank()
          Text(`${device.targetTemp ?? 26}℃`).fontSize(16)
        }
        .width('100%')
        .margin({ top: 8 })
        Slider({ value: device.targetTemp ?? 26, min: 16, max: 30, style: SliderStyle.OutSet })
          .onChange((v: number) => {
            this.onAirconTemp(device.id, v);
          })
        Row() {
          Text('风速').fontSize(14).fontColor('#555')
          Select([{ value: '低风' }, { value: '中风' }, { value: '高风' }])
            .selected(this.airconSpeedIndex(device.speed))
            .onSelect((index: number) => {
              this.onAirconSpeed(device.id, index);
            })
        }
        .width('100%')
        .margin({ top: 8 })
      }

      if (device.id === 'curtain') {
        Row() {
          Text('开合度').fontSize(14).fontColor('#555')
          Slider({ value: device.openPercent ?? 0, min: 0, max: 100, style: SliderStyle.OutSet })
            .layoutWeight(1)
            .onChange((v: number) => {
              this.onCurtain(device.id, v);
            })
          Text(`${device.openPercent ?? 0}%`).fontSize(14)
        }
        .width('100%')
        .margin({ top: 8 })
      }

      if (device.id === 'door') {
        Button(device.locked ? '已上锁 · 点击解锁' : '已解锁 · 点击上锁')
          .type(ButtonType.Capsule)
          .backgroundColor(device.locked ? '#5B7FFF' : '#8FA3C8')
          .width('100%')
          .margin({ top: 8 })
          .onClick(() => {
            this.onDoorToggle(device.id, !device.locked);
          })
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .margin({ bottom: 12 })
  }

  build() {
    Scroll() {
      Column() {
        // 标题
        Column() {
          Text('智宿管家')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
          Text('智能宿舍规则联动仿真系统')
            .fontSize(13)
            .fontColor('#666')
            .margin({ top: 4 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .margin({ bottom: 14 })

        // 环境概览
        Row() {
          Column() {
            Text(`${this.env.temp}℃`).fontSize(20).fontWeight(FontWeight.Bold)
            Text('温度').fontSize(12).fontColor('#666')
          }
          .layoutWeight(1)
          Column() {
            Text(`${this.env.humidity}%`).fontSize(20).fontWeight(FontWeight.Bold)
            Text('湿度').fontSize(12).fontColor('#666')
          }
          .layoutWeight(1)
          Column() {
            Text(`${this.env.light}`).fontSize(20).fontWeight(FontWeight.Bold)
            Text('光照').fontSize(12).fontColor('#666')
          }
          .layoutWeight(1)
        }
        .width('100%')
        .padding(14)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .margin({ bottom: 14 })

        // 情景模式
        Text('情景模式')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .margin({ bottom: 10 })
        Row() {
          ForEach(this.scenes, (scene: Scene) => {
            Button(scene.name)
              .type(ButtonType.Capsule)
              .layoutWeight(1)
              .backgroundColor('#5B7FFF')
              .margin({ right: 8 })
              .onClick(() => {
                this.runScene(scene.id);
              })
          })
        }
        .width('100%')
        .margin({ bottom: 16 })

        // 设备控制
        Text('设备控制')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .margin({ bottom: 10 })
        ForEach(this.devices, (device: DeviceState) => {
          this.deviceCard(device)
        })

        // 规则列表
        Row() {
          Text('联动规则')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
          Blank()
          Button(this.showRuleForm ? '收起' : '新增规则')
            .type(ButtonType.Capsule)
            .backgroundColor('#38B6A6')
            .onClick(() => {
              this.showRuleForm = !this.showRuleForm;
            })
        }
        .width('100%')
        .margin({ bottom: 10 })

        if (this.showRuleForm) {
          Column() {
            TextInput({ placeholder: '规则名称', text: this.formName })
              .onChange((v: string) => {
                this.formName = v;
              })
              .margin({ bottom: 8 })
            Row() {
              Select([{ value: '温度' }, { value: '湿度' }, { value: '光照' }])
                .onSelect((index: number) => {
                  this.formMetric = index === 0 ? 'temp' : index === 1 ? 'humidity' : 'light';
                })
              Blank()
              Select([{ value: '>' }, { value: '<' }, { value: '=' }])
                .onSelect((index: number) => {
                  this.formOp = index === 0 ? '>' : index === 1 ? '<' : '=';
                })
              Blank()
              TextInput({ placeholder: '阈值', text: this.formThreshold })
                .type(InputType.Number)
                .layoutWeight(1)
                .onChange((v: string) => {
                  this.formThreshold = v;
                })
            }
            .margin({ bottom: 8 })
            Row() {
              Select([
                { value: '照明灯' }, { value: '空调' }, { value: '窗帘' },
                { value: '门锁' }, { value: '插座' }
              ])
                .onSelect((index: number) => {
                  const ids = ['light', 'aircon', 'curtain', 'door', 'socket'];
                  this.formDevice = ids[index];
                })
              Blank()
              Select([
                { value: '开关' }, { value: '亮度' }, { value: '模式' },
                { value: '温度' }, { value: '风速' }, { value: '开合' }, { value: '上锁' }
              ])
                .onSelect((index: number) => {
                  const acts = ['on', 'brightness', 'mode', 'targetTemp', 'speed', 'openPercent', 'locked'];
                  this.formAction = acts[index];
                })
            }
            .margin({ bottom: 8 })
            TextInput({ placeholder: '动作值：开关/上锁填 true 或 false；亮度/温度/开合填数字；模式填 cool/fan/heat；风速填 low/mid/high', text: this.formValue })
              .onChange((v: string) => {
                this.formValue = v;
              })
              .margin({ bottom: 8 })
            Button('保存规则')
              .type(ButtonType.Capsule)
              .backgroundColor('#5B7FFF')
              .width('100%')
              .onClick(() => {
                this.submitRule();
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(16)
          .margin({ bottom: 12 })
        }

        ForEach(this.rules, (rule: Rule) => {
          Column() {
            Row() {
              Text(rule.name).fontSize(16).fontWeight(FontWeight.Bold)
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
                .onChange(() => {
                  this.manager.toggleRule(rule.id);
                  this.manager.saveAll();
                  this.refresh();
                })
              Button('删除')
                .type(ButtonType.Capsule)
                .backgroundColor('#E56363')
                .margin({ left: 8 })
                .onClick(() => {
                  this.manager.deleteRule(rule.id);
                  this.manager.saveAll();
                  this.refresh();
                })
            }
            .width('100%')
            Text(`条件：${rule.conditions.map((c: Condition) => this.conditionText(c)).join(' 且 ')}`)
              .fontSize(13)
              .fontColor('#555')
              .margin({ top: 6 })
            Text(`动作：${rule.actions.map((a: Action) => this.actionText(a)).join('；')}`)
              .fontSize(13)
              .fontColor('#555')
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(16)
          .margin({ bottom: 12 })
        })

        // 联动日志
        Text('联动日志')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .margin({ bottom: 10 })
        if (this.logs.length === 0) {
          Text('暂无联动记录')
            .fontSize(14)
            .fontColor('#888')
            .width('100%')
            .padding(14)
        }
        ForEach(this.logs, (log: LogEntry) => {
          Column() {
            Row() {
              Text(log.source).fontSize(15).fontWeight(FontWeight.Bold)
              Blank()
              Text(log.time).fontSize(12).fontColor('#888')
            }
            .width('100%')
            Text(log.message).fontSize(13).fontColor('#444').margin({ top: 4 })
            Text(log.result).fontSize(12).fontColor('#38B6A6').margin({ top: 4 })
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(16)
          .margin({ bottom: 10 })
        })
      }
      .width('100%')
      .padding(14)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F4F8')
  }
}
