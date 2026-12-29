// Palanca de cambios para Aparcar VR con un Arduino UNO y un joystick (KY-023 o el del kit).
//   Joystick   Arduino
//   GND        GND
//   +5V        5V
//   VRx        A0
//   VRy        A1
//   SW         2
// Sube este programa al Arduino, cierra el IDE (o el monitor serie) y abre «puente_palanca.bat».

const int EJE_X = A0, EJE_Y = A1, BOTON = 2;

void setup() {
  pinMode(BOTON, INPUT_PULLUP);
  Serial.begin(115200);
}

void loop() {
  Serial.print("P ");
  Serial.print(analogRead(EJE_X));
  Serial.print(' ');
  Serial.print(analogRead(EJE_Y));
  Serial.print(' ');
  Serial.println(digitalRead(BOTON) == LOW ? 1 : 0);
  delay(20);  // 50 veces por segundo
}
